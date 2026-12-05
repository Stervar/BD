-- 1. Триггер для автоматического обновления updated_at при любом изменении строки
CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at := current_timestamp;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_users_updated_at
BEFORE UPDATE ON users
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

-- 2. Усиленный триггер хеширования пароля
CREATE OR REPLACE FUNCTION hash_user_password()
RETURNS TRIGGER AS $$
BEGIN
    -- Если пароль уже является валидным bcrypt-хешем, не трогаем его
    IF NEW.password_hash ~ '^\$2[aby]\$\d{2}\$[./A-Za-z0-9]{53}$' THEN
        RETURN NEW;
    END IF;

    -- Защита от пустых и слишком коротких паролей
    IF NEW.password_hash IS NULL OR length(NEW.password_hash) < 8 THEN
        RAISE EXCEPTION 'Пароль должен содержать минимум 8 символов';
    END IF;

    -- Ограничение алгоритма bcrypt (максимум 72 байта)
    IF octet_length(NEW.password_hash) > 72 THEN
        RAISE EXCEPTION 'Пароль слишком длинный (максимум 72 байта)';
    END IF;

    -- Проверка базовой сложности: хотя бы одна буква и одна цифра
    IF NEW.password_hash !~ '[A-Za-zА-Яа-я]' OR NEW.password_hash !~ '[0-9]' THEN
        RAISE EXCEPTION 'Пароль должен содержать хотя бы одну букву и одну цифру';
    END IF;

    -- Хешируем с солью bcrypt и высокой сложностью (cost = 12)
    NEW.password_hash := crypt(NEW.password_hash, gen_salt('bf', 12));

    -- При смене пароля сбрасываем счетчик неудачных попыток и блокировку
    IF TG_OP = 'UPDATE' THEN
        NEW.failed_login_attempts := 0;
        NEW.locked_until := NULL;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_hash_password
BEFORE INSERT OR UPDATE OF password_hash ON users
FOR EACH ROW
EXECUTE FUNCTION hash_user_password();

-- 3. Вспомогательная функция для безопасной проверки пароля при входе
CREATE OR REPLACE FUNCTION verify_user_password(p_login text, p_password text)
RETURNS boolean AS $$
DECLARE
    v_hash text;
BEGIN
    SELECT password_hash INTO v_hash
    FROM users
    WHERE lower(email) = lower(p_login) OR lower(name) = lower(p_login);

    IF v_hash IS NULL THEN
        RETURN false;
    END IF;

    RETURN (v_hash = crypt(p_password, v_hash));
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 4. Добавляем функцию для безопасного входа
CREATE OR REPLACE FUNCTION login_user(p_login text, p_password text)
RETURNS users AS $$
DECLARE
    v_user users%ROWTYPE;
    v_hash text;
    v_attempts int;
    v_locked_until timestamp;
BEGIN
    -- Проверяем, что пользователь существует
    SELECT * INTO v_user
    FROM users
    WHERE lower(email) = lower(p_login) OR lower(name) = lower(p_login);
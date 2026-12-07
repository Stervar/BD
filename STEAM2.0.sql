CREATE SCHEMA IF NOT EXISTS public;
SET search_path TO public;

DROP FUNCTION IF EXISTS verify_user_password(text, text) CASCADE;
DROP TABLE IF EXISTS user_wallets CASCADE;
DROP TABLE IF EXISTS user_security CASCADE;
DROP TABLE IF EXISTS user_profiles CASCADE;
DROP TABLE IF EXISTS users CASCADE;
DROP FUNCTION IF EXISTS hash_user_password() CASCADE;
DROP FUNCTION IF EXISTS create_user_related_records() CASCADE;
DROP FUNCTION IF EXISTS set_updated_at() CASCADE;

CREATE EXTENSION IF NOT EXISTS pgcrypto SCHEMA public;

create table users (
    id bigint generated always as identity primary key,
    name varchar(30) not null check (name ~ '^[a-zA-Z0-9_]{4,30}$'),
    full_name varchar(100),
    avatar_url text,
    status varchar(20) not null default 'active' check (status in ('active', 'blocked', 'deleted')),
    role varchar(20) not null default 'user' check (role in ('user', 'moderator', 'admin')),
    is_private boolean not null default false,
    created_at timestamptz not null default current_timestamp,
    updated_at timestamptz not null default current_timestamp
);

create unique index idx_users_name_lower on users (lower(name));

create table user_profiles (
    user_id bigint primary key references users(id) on delete cascade,
    bio varchar(300),
    birth_date date check (birth_date <= current_date - interval '13 years' and birth_date >= '1900-01-01'),
    gender varchar(20) check (gender in ('male', 'female', 'other')),
    city varchar(100),
    country_code varchar(2) check (country_code ~ '^[A-Z]{2}$'),
    time_zone varchar(64) not null default 'UTC',
    updated_at timestamptz not null default current_timestamp
);

create table user_security (
    user_id bigint primary key references users(id) on delete cascade,
    email varchar(255) not null check (email ~* '^.+@.+\..+$'),
    password_hash varchar(255) not null check (length(trim(password_hash)) >= 50),
    is_email_verified boolean not null default false,
    failed_login_attempts smallint not null default 0 check (failed_login_attempts >= 0),
    locked_until timestamptz,
    registration_ip inet,
    last_login_at timestamptz,
    updated_at timestamptz not null default current_timestamp
);

create unique index idx_user_security_email_lower on user_security (lower(email));

create table user_wallets (
    user_id bigint primary key references users(id) on delete cascade,
    balance decimal(10, 2) not null default 0 check (balance >= 0),
    updated_at timestamptz not null default current_timestamp
);

--2. Финансы и заказы:
create table wallet_transactions (
id bigint generated always as identity primary key,
);

create table orders (
id bigint generated always as identity primary key,
);

create table  basket (
id bigint generated always as identity primary key,
);

create table wishlist (
id bigint generated always as identity primary key,
);

-- 3.Каталог игр:
create table publishers (
id bigint generated always as identity primary key,
);

create table games (
id bigint generated always as identity primary key,
);

create table game_media (
id bigint generated always as identity primary key,
);

create table tags (
id bigint generated always as identity primary key,
);

create table game_tags (
id bigint generated always as identity primary key,
);

create table discounts (
id bigint generated always as identity primary key,
);

create table featured_collections (
id bigint generated always as identity primary key,
);
--4. DLC, требования и новости:
create table  game_system_requirements (
id bigint generated always as identity primary key,
);

create table game_news (
id bigint generated always as identity primary key,
);
--5. Библиотека и достижения: 
create table user_library (
id bigint generated always as identity primary key,
);

create table achievements (
id bigint generated always as identity primary key,
);

create table user_achievements (
id bigint generated always as identity primary key,
);

create table reviews (
id bigint generated always as identity primary key,
);
--6. Инвентарь и Торговая площадка:
create table items (
id bigint generated always as identity primary key,
);

create table user_inventory (
id bigint generated always as identity primary key,
);

create table  market_listings (
id bigint generated always as identity primary key,
);

create table market_trades (
id bigint generated always as identity primary key,
);
--7. Мастерская (Workshop)
create table workshop_items (
id bigint generated always as identity primary key,
);

create table  user_workshop_subscriptions (
id bigint generated always as identity primary key,
);
--8. Подарки и ключи:
create table game_gifts (
id bigint generated always as identity primary key,
);

create table activation_keys (
id bigint generated always as identity primary key,
);
--9. Возвраты и поддержка:
create table  refund_requests (
id bigint generated always as identity primary key,
);

create table support_tickets (
id bigint generated always as identity primary key,
);

create table support_messages (
id bigint generated always as identity primary key,
);
--10. Социум и контент:
create table friendships (
id bigint generated always as identity primary key,
);

create table reports (
id bigint generated always as identity primary key,
);

create table static_pages (
id bigint generated always as identity primary key,
);





--ЗДЕСЬ ФУНКЦИЯ ЧТОБЫ СОЗДОВАЛСЯ СРАЗУ ПУСТОЙ АКАУНТ В ЮЗЕРЕ С ИНФОЙ И БАЛИКОМ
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

CREATE TRIGGER trg_user_profiles_updated_at
BEFORE UPDATE ON user_profiles
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_user_security_updated_at
BEFORE UPDATE ON user_security
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_user_wallets_updated_at
BEFORE UPDATE ON user_wallets
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

CREATE OR REPLACE FUNCTION create_user_related_records()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO user_profiles (user_id) VALUES (NEW.id);
    INSERT INTO user_wallets (user_id) VALUES (NEW.id);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_after_user_insert
AFTER INSERT ON users
FOR EACH ROW
EXECUTE FUNCTION create_user_related_records();

--ЗДЕСЬ ФУНКЦИЯ ДЛЯ ХЕШЕЙ
CREATE OR REPLACE FUNCTION hash_user_password()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.password_hash ~ '^\$2[aby]\$\d{2}\$[./A-Za-z0-9]{53}$' THEN
        RETURN NEW;
    END IF;

    IF NEW.password_hash IS NULL OR length(NEW.password_hash) < 8 THEN
        RAISE EXCEPTION 'Пароль должен содержать минимум 8 символов';
    END IF;

    IF octet_length(NEW.password_hash) > 72 THEN
        RAISE EXCEPTION 'Пароль слишком длинный (максимум 72 байта)';
    END IF;

    IF NEW.password_hash !~ '[A-Za-zА-Яа-я]' OR NEW.password_hash !~ '[0-9]' THEN
        RAISE EXCEPTION 'Пароль должен содержать хотя бы одну букву и одну цифру';
    END IF;

    NEW.password_hash := crypt(NEW.password_hash, gen_salt('bf', 12));

    IF TG_OP = 'UPDATE' THEN
        NEW.failed_login_attempts := 0;
        NEW.locked_until := NULL;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_hash_password
BEFORE INSERT OR UPDATE OF password_hash ON user_security
FOR EACH ROW
EXECUTE FUNCTION hash_user_password();

CREATE OR REPLACE FUNCTION verify_user_password(p_login text, p_password text)
RETURNS boolean AS $$
DECLARE
    v_hash text;
BEGIN
    SELECT s.password_hash INTO v_hash
    FROM user_security s
    JOIN users u ON u.id = s.user_id
    WHERE lower(s.email) = lower(p_login) OR lower(u.name) = lower(p_login);

    IF v_hash IS NULL THEN
        RETURN false;
    END IF;

    RETURN (v_hash = crypt(p_password, v_hash));
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
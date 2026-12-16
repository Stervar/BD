CREATE SCHEMA IF NOT EXISTS public;
SET search_path TO public;


DROP FUNCTION IF EXISTS verify_user_password(text, text) CASCADE;
DROP FUNCTION IF EXISTS hash_user_password() CASCADE;
DROP FUNCTION IF EXISTS create_user_related_records() CASCADE;
DROP FUNCTION IF EXISTS set_updated_at() CASCADE;

DROP TABLE IF EXISTS static_pages CASCADE;
DROP TABLE IF EXISTS reports CASCADE;
DROP TABLE IF EXISTS friendships CASCADE;
DROP TABLE IF EXISTS support_messages CASCADE;
DROP TABLE IF EXISTS support_tickets CASCADE;
DROP TABLE IF EXISTS refund_requests CASCADE;
DROP TABLE IF EXISTS activation_keys CASCADE;
DROP TABLE IF EXISTS game_gifts CASCADE;
DROP TABLE IF EXISTS user_workshop_subscriptions CASCADE;
DROP TABLE IF EXISTS workshop_items CASCADE;
DROP TABLE IF EXISTS market_trades CASCADE;
DROP TABLE IF EXISTS market_listings CASCADE;
DROP TABLE IF EXISTS user_inventory CASCADE;
DROP TABLE IF EXISTS items CASCADE;
DROP TABLE IF EXISTS reviews CASCADE;
DROP TABLE IF EXISTS user_achievements CASCADE;
DROP TABLE IF EXISTS achievements CASCADE;
DROP TABLE IF EXISTS user_library CASCADE;
DROP TABLE IF EXISTS game_news CASCADE;
DROP TABLE IF EXISTS game_system_requirements CASCADE;
DROP TABLE IF EXISTS featured_collections CASCADE;
DROP TABLE IF EXISTS discounts CASCADE;
DROP TABLE IF EXISTS wishlist CASCADE;
DROP TABLE IF EXISTS basket CASCADE;
DROP TABLE IF EXISTS order_items CASCADE;
DROP TABLE IF EXISTS wallet_transactions CASCADE;
DROP TABLE IF EXISTS orders CASCADE;
DROP TABLE IF EXISTS game_media CASCADE;
DROP TABLE IF EXISTS system_requirements CASCADE;
DROP TABLE IF EXISTS game_tags CASCADE;
DROP TABLE IF EXISTS games CASCADE;
DROP TABLE IF EXISTS tags CASCADE;
DROP TABLE IF EXISTS publishers CASCADE;
DROP TABLE IF EXISTS users_wallets CASCADE;
DROP TABLE IF EXISTS users_security CASCADE;
DROP TABLE IF EXISTS users_profiles CASCADE;
DROP TABLE IF EXISTS users CASCADE;

CREATE EXTENSION IF NOT EXISTS pgcrypto SCHEMA public;

-- 1.Пользователи: схема 4форматного Юзера
create table users (
    id bigint generated always as identity primary key,
    name varchar(30) not null check (name ~ '^[a-zA-Z0-9_]{4,30}$'),
    full_name varchar(100) check (length(trim(full_name)) > 0),
    avatar_url text check (length(trim(avatar_url)) > 0),
    status varchar(20) not null default 'active' check (status in ('active', 'blocked', 'deleted')),
    role varchar(20) not null default 'user' check (role in ('user', 'moderator', 'admin')),
    is_private boolean not null default false,
    created_at timestamptz not null default current_timestamp,
    updated_at timestamptz not null default current_timestamp
);

create unique index idx_users_name_lower on users (lower(name));

create table users_profiles (
    user_id bigint primary key references users(id) on delete cascade,
    bio varchar(300) check (length(trim(bio)) > 0),
    birth_date date check (birth_date <= current_date - interval '13 years' and birth_date >= '1926-01-01'),
    gender varchar(20) check (gender in ('male', 'female', 'other')),
    city varchar(100) check (length(trim(city)) > 0),
    country_code varchar(2) check (country_code ~ '^[A-Z]{2}$'),
    time_zone varchar(64) not null default 'UTC' check (time_zone ~ '^[A-Za-z_]+/[A-Za-z_]+$' or time_zone = 'UTC'),
    updated_at timestamptz not null default current_timestamp
);

create table users_security (
    user_id bigint primary key references users(id) on delete cascade,
    email varchar(255) not null check (email ~* '^.+@.+\..+$'),
    password_hash varchar(255) not null check (length(trim(password_hash)) >= 50),
    is_email_verified boolean not null default false,
    failed_login_attempts smallint not null default 0 check (failed_login_attempts >= 0),
    locked_until timestamptz,
    registration_ip inet,
    last_login_at timestamptz check (last_login_at <= current_timestamp),
    updated_at timestamptz not null default current_timestamp
);

create unique index idx_user_security_email_lower on users_security (lower(email));

create table users_wallets (
    user_id bigint primary key references users(id) on delete cascade,
    balance decimal(10, 2) not null default 0 check (balance >= 0),
    updated_at timestamptz not null default current_timestamp
);

-- 2.Каталог игр:
create table publishers (
    id bigint generated always as identity primary key,
    name varchar(255) not null check (length(trim(name)) > 0),
    description text check (length(trim(description)) > 0),
    website_url text check (length(trim(website_url)) > 0),
    logo_url text check (length(trim(logo_url)) > 0),
    country_code varchar(2) check (country_code ~ '^[A-Z]{2}$'),
    time_zone varchar(64) not null default 'UTC',
    created_at timestamptz not null default current_timestamp
); 

create table tags (
    id bigint generated always as identity primary key,
    name varchar(255) not null unique check (length(trim(name)) > 0)
);

create table games (
    id bigint generated always as identity primary key,
    publisher_id bigint not null references publishers(id) on delete restrict,
    name varchar(255) not null check (length(trim(name)) > 0),
    description text not null check (length(trim(description)) > 0),
    icon_url text not null check (length(trim(icon_url)) > 0),
    price numeric(10, 2) not null check (price >= 0),
    release_date date check (release_date >= '1970-01-01' and release_date <= current_date + interval '3 years')
--Сделанно так чтобы игру можно будет выставить в будущем но слишком далеко   
);

create table game_tags (
    id bigint generated always as identity primary key,
    game_id bigint not null references games(id) on delete cascade,
    tag_id bigint not null references tags(id) on delete cascade,
    unique (game_id, tag_id)
);

create table system_requirements (
    id bigint generated always as identity primary key,
    game_id bigint not null references games(id) on delete cascade,
    requirement_type varchar(20) not null check (requirement_type in ('minimum', 'recommended')),
    os varchar(100) not null check (length(trim(os)) > 0),
    processor varchar(150) not null check (length(trim(processor)) > 0),
    ram_gb int not null check (ram_gb > 0),
    graphics varchar(150) not null check (length(trim(graphics)) > 0),
    storage_gb int not null check (storage_gb > 0),
    directx varchar(100) check (length(trim(directx)) > 0),
    net varchar(150) check (length(trim(net)) > 0),
    additionally text check (length(trim(additionally)) > 0),
    unique (game_id, requirement_type) --Эта конструкция запрещает создавать для одной и
    -- той же игры два одинаковых набора системных требований
);

create table game_media (
    id bigint generated always as identity primary key,
    game_id bigint not null references games(id) on delete cascade,
    media_url text not null check (length(trim(media_url)) > 0),
    media_type varchar(20) not null check (media_type in ('image', 'video', 'header', 'capsule', 'background', 'logo')),
    sort_order int not null default 0 check (sort_order >= 0)--чтобы база выдавала скриношты и ивдео в правильном
    -- порядке
);
create unique index idx_game_media_single_types on game_media (game_id, media_type) where media_type in ('header', 'capsule', 'background', 'logo');
--это частичный уникальный индекс (partial unique index), который запрещает загружать больше одной обложки, капсулы,
-- фона или логотипа для одной игры, но разрешает добавлять сколько угодно скриншотов и видео

--3. Финансы и заказы:
create table orders (
    id bigint generated always as identity primary key,
    users_id bigint not null references users(id) on delete restrict,
    game_addition_date timestamptz not null default current_timestamp,
    sort_game int not null default 0 check (sort_game >= 0),
    total_summ numeric(10, 2) not null check (total_summ >= 0),
    status varchar(20) not null default 'completed' check (status in ('pending', 'completed', 'refunded', 'cancelled'))
);

create table wallet_transactions (
    id bigint generated always as identity primary key,
    users_id bigint not null references users(id) on delete restrict,
    orders_id bigint references orders(id) on delete restrict,
    summ numeric(10,2) not null check (summ > 0),
    status varchar(20) not null default 'completed' check (status in ('pending', 'completed', 'failed')),
    created_date timestamptz not null default current_timestamp,
    type varchar(50) not null check (type in('deposit', 'purchase', 'refund')),
    check ((type = 'deposit' and orders_id is null) or (type in ('purchase', 'refund') and orders_id is not null))
);

create table order_items (
    id bigint generated always as identity primary key,
    recipient_id bigint references users(id) on delete set null,
    orders_id bigint not null references orders(id) on delete cascade,
    games_id bigint not null references games(id) on delete restrict,
    price_paid numeric(10, 2) not null check (price_paid >= 0)
);

create unique index idx_order_items_self_unique on order_items (orders_id, games_id) where recipient_id is null;
create unique index idx_order_items_gift_unique on order_items (orders_id, games_id, recipient_id) where recipient_id is not null;


create table basket (
    id bigint generated always as identity primary key,
    recipient_id bigint references users(id) on delete set null,
    users_id bigint not null references users(id) on delete cascade,
    games_id bigint not null references games(id) on delete cascade,
    sort_game int not null default 0 check (sort_game >= 0),
    game_addition_date timestamptz not null default current_timestamp
);

create unique index idx_basket_self_unique on basket (users_id, games_id) where recipient_id is null;
create unique index idx_basket_gift_unique on basket (users_id, games_id, recipient_id) where recipient_id is not null;


create table wishlist (
    id bigint generated always as identity primary key,
    users_id bigint not null references users(id) on delete cascade,
    games_id bigint not null references games(id) on delete cascade,
    game_addition_date timestamptz not null default current_timestamp,
    sort_game int not null default 0 check (sort_game >= 0),
    notify_on_discount boolean not null default true,--это поле хранит настройку пользователя 
    --присылать ли ему письмо на почту, когда на игру из списка желаемого появится скидка.
    unique (users_id, games_id)
);

create index idx_orders_users_id on orders (users_id);
create index idx_wallet_transactions_users_id on wallet_transactions (users_id);
create index idx_wallet_transactions_orders_id on wallet_transactions (orders_id);

create table discounts (
id bigint generated always as identity primary key

);

create table featured_collections (
id bigint generated always as identity primary key
);
--4. DLC, требования и новости:
create table  game_system_requirements (
id bigint generated always as identity primary key
);

create table game_news (
id bigint generated always as identity primary key
);
--5. Библиотека и достижения: 
create table user_library (
    id bigint generated always as identity primary key,
    user_id bigint not null references users(id) on delete cascade,
    games_id bigint not null references games(id) on delete cascade,
    playtime_seconds bigint not null default 0 check (playtime_seconds >= 0),
    last_played_at timestamptz check (last_played_at <= current_timestamp),
    install_status varchar(20) not null default 'not_installed' check (install_status in ('not_installed', 'installing', 'installed', 'running')),
    is_favorite boolean not null default false,
    is_hidden boolean not null default false,
    game_addition_date timestamptz not null default current_timestamp,
    sort_game int not null default 0 check (sort_game >= 0),
    unique (user_id, games_id)
);
create index idx_user_library_games_id on user_library (games_id);

create table achievements (
id bigint generated always as identity primary key
);

create table user_achievements (
id bigint generated always as identity primary key
);

create table reviews (
id bigint generated always as identity primary key
);
--6. Инвентарь и Торговая площадка:
create table items (
id bigint generated always as identity primary key
);

create table user_inventory (
id bigint generated always as identity primary key
);

create table  market_listings (
id bigint generated always as identity primary key
);

create table market_trades (
id bigint generated always as identity primary key
);
--7. Мастерская (Workshop)
create table workshop_items (
id bigint generated always as identity primary key
);

create table  user_workshop_subscriptions (
id bigint generated always as identity primary key
);
--8. Подарки и ключи:
create table game_gifts (
id bigint generated always as identity primary key
);

create table activation_keys (
id bigint generated always as identity primary key
);
--9. Возвраты и поддержка:
create table  refund_requests (
id bigint generated always as identity primary key
);

create table support_tickets (
id bigint generated always as identity primary key
);

create table support_messages (
id bigint generated always as identity primary key
);
--10. Социум и контент:
create table friendships (
id bigint generated always as identity primary key
);

create table reports (
id bigint generated always as identity primary key
);

create table static_pages (
id bigint generated always as identity primary key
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

CREATE TRIGGER trg_users_profiles_updated_at
BEFORE UPDATE ON users_profiles
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_user_security_updated_at
BEFORE UPDATE ON users_security-
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_user_wallets_updated_at
BEFORE UPDATE ON users_wallets
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

CREATE OR REPLACE FUNCTION create_user_related_records()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO users_profiles (user_id) VALUES (NEW.id);
    INSERT INTO users_wallets (user_id) VALUES (NEW.id);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_after_users_insert
AFTER INSERT ON users
FOR EACH ROW
EXECUTE FUNCTION create_user_related_records();

--ЗДЕСЬ ФУНКЦИЯ ДЛЯ ХЕШЕЙ
CREATE OR REPLACE FUNCTION hash_users_password()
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
BEFORE INSERT OR UPDATE OF password_hash ON users_security
FOR EACH ROW
EXECUTE FUNCTION hash_users_password();

CREATE OR REPLACE FUNCTION verify_users_password(p_login text, p_password text)
RETURNS boolean AS $$
DECLARE
    v_hash text;
BEGIN
    SELECT s.password_hash INTO v_hash
    FROM users_security s
    JOIN users u ON u.id = s.user_id
    WHERE lower(s.email) = lower(p_login) OR lower(u.name) = lower(p_login);

    IF v_hash IS NULL THEN
        RETURN false;
    END IF;

    RETURN (v_hash = crypt(p_password, v_hash));
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
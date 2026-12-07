CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- 1. ЯДРО: легкая и сверхбыстрая таблица для связей по всей БД
CREATE TABLE users (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name varchar(30) NOT NULL CHECK (name ~ '^[a-zA-Z0-9_]{4,30}$'),
    full_name varchar(100),
    avatar_url text,
    status varchar(20) NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'blocked', 'deleted')),
    role varchar(20) NOT NULL DEFAULT 'user' CHECK (role IN ('user', 'moderator', 'admin')),
    is_private boolean NOT NULL DEFAULT false,
    created_at timestamptz NOT NULL DEFAULT current_timestamp,
    updated_at timestamptz NOT NULL DEFAULT current_timestamp
);

CREATE UNIQUE INDEX idx_users_name_lower ON users (lower(name));

-- 2. ПРОФИЛЬ: личная информация (связь 1 к 1 с users)
CREATE TABLE user_profiles (
    user_id bigint PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    bio varchar(300),
    birth_date date CHECK (birth_date <= current_date - interval '13 years' AND birth_date >= '1900-01-01'),
    gender varchar(20) CHECK (gender IN ('male', 'female', 'other')),
    city varchar(100),
    country_code varchar(2) CHECK (country_code ~ '^[A-Z]{2}$'),
    time_zone varchar(64) NOT NULL DEFAULT 'UTC',
    updated_at timestamptz NOT NULL DEFAULT current_timestamp
);

-- 3. БЕЗОПАСНОСТЬ: изолированные данные для входа (связь 1 к 1 с users)
CREATE TABLE user_security (
    user_id bigint PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    email varchar(255) NOT NULL CHECK (email ~* '^.+@.+\..+$'),
    password_hash varchar(255) NOT NULL CHECK (length(trim(password_hash)) >= 50),
    is_email_verified boolean NOT NULL DEFAULT false,
    failed_login_attempts smallint NOT NULL DEFAULT 0 CHECK (failed_login_attempts >= 0),
    locked_until timestamptz,
    registration_ip inet,
    last_login_at timestamptz,
    updated_at timestamptz NOT NULL DEFAULT current_timestamp
);

CREATE UNIQUE INDEX idx_user_security_email_lower ON user_security (lower(email));

-- 4. КОШЕЛЕК: часто обновляемые финансовые данные (связь 1 к 1 с users)
CREATE TABLE user_wallets (
    user_id bigint PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    balance decimal(10, 2) NOT NULL DEFAULT 0 CHECK (balance >= 0),
    updated_at timestamptz NOT NULL DEFAULT current_timestamp
);

-- 5. ХЕШИНГ: хэширование паролей
CREATE TABLE user_hashes (
    user_id bigint PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    hash text NOT NULL,
    attempts int NOT NULL DEFAULT 0 CHECK (attempts >= 0),
    locked_until timestamptz,
    updated_at timestamptz NOT NULL DEFAULT current_timestamp
);

-- 6. СМС: отправка смс на номер телефона
CREATE TABLE user_sms (
    user_id bigint PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    phone_number varchar(15) NOT NULL CHECK (phone_number ~ '^\d{10}$'),
    message text NOT NULL,
    sent_at timestamptz NOT NULL DEFAULT current_timestamp,
    updated_at timestamptz NOT NULL DEFAULT current_timestamp
);

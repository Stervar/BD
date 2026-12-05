CREATE TABLE age_ratings (
    id SERIAL PRIMARY KEY,
    rating_code VARCHAR(10) NOT NULL UNIQUE
);

CREATE TABLE genres (
    id SERIAL PRIMARY KEY,
    name VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE professions (
    id SERIAL PRIMARY KEY,
    name VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE tariff_plans (
    id SERIAL PRIMARY KEY,
    name VARCHAR(50) NOT NULL UNIQUE, 
    monthly_price NUMERIC(10, 2) NOT NULL CHECK (monthly_price >= 0),
    max_video_quality VARCHAR(20) NOT NULL,
    max_screens INT NOT NULL CHECK (max_screens > 0)
);


CREATE TABLE persons (
    id SERIAL PRIMARY KEY,
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    birth_date DATE CHECK (birth_date > '1900-01-01'),
    country VARCHAR(100)
);

CREATE TABLE content (
    id SERIAL PRIMARY KEY,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    release_year INT NOT NULL CHECK (release_year >= 1895), 
    end_year INT CHECK (end_year >= release_year),         
    age_rating_id INT NOT NULL REFERENCES age_ratings(id) ON DELETE RESTRICT,
    country VARCHAR(100),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    content_type VARCHAR(10) NOT NULL CHECK (content_type IN ('movie', 'series'))
);

CREATE TABLE movies (
    content_id INT PRIMARY KEY REFERENCES content(id) ON DELETE CASCADE,
    duration_minutes INT NOT NULL CHECK (duration_minutes > 0)
);

CREATE TABLE seasons (
    id SERIAL PRIMARY KEY,
    content_id INT NOT NULL REFERENCES content(id) ON DELETE CASCADE,
    season_number INT NOT NULL CHECK (season_number > 0),
    UNIQUE (content_id, season_number)
);

CREATE TABLE episodes (
    id SERIAL PRIMARY KEY,
    season_id INT NOT NULL REFERENCES seasons(id) ON DELETE CASCADE,
    episode_number INT NOT NULL CHECK (episode_number > 0),
    title VARCHAR(255) NOT NULL,
    duration_minutes INT NOT NULL CHECK (duration_minutes > 0),
    description TEXT,
    UNIQUE (season_id, episode_number)
);

CREATE TABLE content_genres (
    content_id INT REFERENCES content(id) ON DELETE CASCADE,
    genre_id INT REFERENCES genres(id) ON DELETE CASCADE,
    PRIMARY KEY (content_id, genre_id)
);

CREATE TABLE content_crew (
    content_id INT REFERENCES content(id) ON DELETE CASCADE,
    person_id INT REFERENCES persons(id) ON DELETE CASCADE,
    profession_id INT REFERENCES professions(id) ON DELETE RESTRICT,
    character_name VARCHAR(150) DEFAULT NULL, -- заполняется только для актеров
    PRIMARY KEY (content_id, person_id, profession_id)
);

CREATE TABLE accounts (
    id SERIAL PRIMARY KEY,
    email VARCHAR(150) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    registration_date DATE DEFAULT CURRENT_DATE,
    status VARCHAR(20) NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'blocked'))
);

CREATE TABLE profiles (
    id SERIAL PRIMARY KEY,
    account_id INT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    profile_name VARCHAR(50) NOT NULL,
    avatar_url VARCHAR(255),
    interface_language VARCHAR(10) DEFAULT 'ru',
    is_child BOOLEAN NOT NULL DEFAULT FALSE
);

CREATE TABLE subscriptions (
    id SERIAL PRIMARY KEY,
    account_id INT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    tariff_plan_id INT NOT NULL REFERENCES tariff_plans(id) ON DELETE RESTRICT,
    start_date DATE NOT NULL DEFAULT CURRENT_DATE,
    end_date DATE NOT NULL CHECK (end_date >= start_date),
    status VARCHAR(20) NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'expired', 'canceled'))
);


--ЭТО ЗАПОЛНЕНИЕ
INSERT INTO age_ratings (rating_code) VALUES ('0+'), ('6+'), ('12+'), ('16+'), ('18+');

INSERT INTO genres (name) VALUES ('Научная фантастика'), ('Триллер'), ('Детектив'), ('Боевик'), ('Драма'), ('Комедия');

INSERT INTO professions (name) VALUES ('Режиссер'), ('Актер'), ('Сценарист'), ('Оператор'), ('Продюсер');

INSERT INTO tariff_plans (name, monthly_price, max_video_quality, max_screens) VALUES 
('Basic', 399.00, 'SD', 1),
('Standard', 599.00, 'HD', 2),
('Premium', 799.00, 'Ultra HD/4K', 5);

INSERT INTO persons (first_name, last_name, birth_date, country) VALUES 
('Квентин', 'Тарантино', '1963-03-27', 'США'),
('Джеймс', 'Кэмерон', '1954-08-16', 'Канада'),
('Кристофер', 'Нолан', '1970-07-30', 'Великобритания'),
('Леонардо', 'Ди Каприо', '1974-11-11', 'США'),
('Брэд', 'Питт', '1963-12-18', 'США');

INSERT INTO content (title, description, release_year, end_year, age_rating_id, country, content_type) 
VALUES ('Начало', 'Внедрение идеи в сознание', 2010, NULL, 4, 'США', 'movie');
INSERT INTO movies (content_id, duration_minutes) VALUES (1, 148);

INSERT INTO content (title, description, release_year, end_year, age_rating_id, country, content_type) 
VALUES ('Однажды в… Голливуде', 'История актера и его дублера', 2019, NULL, 5, 'США', 'movie');
INSERT INTO movies (content_id, duration_minutes) VALUES (2, 161);

INSERT INTO content (title, description, release_year, end_year, age_rating_id, country, content_type) 
VALUES ('Очень странные дела', 'Таинственные события в городке Хоукинс', 2016, 2025, 4, 'США', 'series');

INSERT INTO seasons (content_id, season_number) VALUES (3, 1); -- ID: 1

INSERT INTO episodes (season_id, episode_number, title, duration_minutes, description) VALUES 
(1, 1, 'Исчезновение Уилла Байерса', 48, 'Мальчик пропадает по пути домой.'),
(1, 2, 'Лысая с Лейпциг-стрит', 55, 'Друзья встречают странную девочку в лесу.');

INSERT INTO content_genres (content_id, genre_id) VALUES 
(1, 1), (1, 2), -- Начало: Фантастика, Триллер
(2, 5), (2, 6), -- Однажды в Голливуде: Драма, Комедия
(3, 1), (3, 2); -- Странные дела: Фантастика, Триллер

INSERT INTO content_crew (content_id, person_id, profession_id, character_name) VALUES (1, 3, 1, NULL);
INSERT INTO content_crew (content_id, person_id, profession_id, character_name) VALUES (1, 4, 2, 'Кобб');
INSERT INTO content_crew (content_id, person_id, profession_id, character_name) VALUES (2, 1, 1, NULL);
INSERT INTO content_crew (content_id, person_id, profession_id, character_name) VALUES (2, 1, 3, NULL);

INSERT INTO accounts (email, password_hash, status) VALUES 
('user1@example.com', 'hash_pass_1', 'active'),
('user2@example.com', 'hash_pass_2', 'active');

INSERT INTO profiles (account_id, profile_name, is_child) VALUES 
(1, 'Пама', FALSE),
(1, 'Детский', TRUE),
(2, 'Мама', FALSE);

INSERT INTO subscriptions (account_id, tariff_plan_id, start_date, end_date, status) VALUES 
(1, 3, '2026-01-01', '2026-12-31', 'active'),
(2, 1, '2026-11-01', '2026-12-01', 'active');

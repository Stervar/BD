DROP TABLE IF EXISTS my_account CASCADE;
DROP TABLE IF EXISTS support CASCADE;
DROP TABLE IF EXISTS mobile_apps CASCADE;
DROP TABLE IF EXISTS install_steam CASCADE;
DROP TABLE IF EXISTS refunds CASCADE;
DROP TABLE IF EXISTS cookies CASCADE;
DROP TABLE IF EXISTS legal CASCADE;
DROP TABLE IF EXISTS accessibility CASCADE;
DROP TABLE IF EXISTS privacy_policy CASCADE;
DROP TABLE IF EXISTS recycling CASCADE;
DROP TABLE IF EXISTS hardware CASCADE;
DROP TABLE IF EXISTS jobs CASCADE;
DROP TABLE IF EXISTS about_valve CASCADE;
DROP TABLE IF EXISTS gift_cards CASCADE;
DROP TABLE IF EXISTS distribution_on_steam CASCADE;
DROP TABLE IF EXISTS steamworks CASCADE;
DROP TABLE IF EXISTS steam_subscriber_agreement CASCADE;
DROP TABLE IF EXISTS about_steam CASCADE;
DROP TABLE IF EXISTS store CASCADE;
DROP TABLE IF EXISTS game_tags CASCADE;
DROP TABLE IF EXISTS game_inside_the_store CASCADE;
DROP TABLE IF EXISTS game_outside_the_store CASCADE;
DROP TABLE IF EXISTS reviews CASCADE;
DROP TABLE IF EXISTS orders CASCADE;
DROP TABLE IF EXISTS wishlist CASCADE;
DROP TABLE IF EXISTS achievements CASCADE;
DROP TABLE IF EXISTS user_library CASCADE;
DROP TABLE IF EXISTS basket CASCADE;
DROP TABLE IF EXISTS discounts CASCADE;
DROP TABLE IF EXISTS game_media CASCADE;
DROP TABLE IF EXISTS game CASCADE;
DROP TABLE IF EXISTS tags CASCADE;
DROP TABLE IF EXISTS accounts CASCADE;



CREATE EXTENSION IF NOT EXISTS pgcrypto; -- Это для хеширования паролей

CREATE TABLE accounts (
    id SERIAL PRIMARY KEY,
    avatar_url TEXT DEFAULT 'https://mysite.com',
    username VARCHAR(20) NOT NULL UNIQUE,
    balance DECIMAL(10, 2) DEFAULT 0 CHECK (balance >= 0),
    email VARCHAR(150) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    registration_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    status VARCHAR(20) NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'blocked'))
);

-- Эта часть кода чтобы сразу создовать хеш пароль(Это я своровал)
CREATE OR REPLACE FUNCTION hash_user_password()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.password_hash NOT LIKE '$2%' THEN
        NEW.password_hash := crypt(NEW.password_hash, gen_salt('bf'));
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_hash_password
BEFORE INSERT OR UPDATE OF password_hash ON accounts
FOR EACH ROW
EXECUTE FUNCTION hash_user_password();

CREATE TABLE tags (
    id SERIAL PRIMARY KEY,
    name VARCHAR(40) NOT NULL UNIQUE
);

CREATE TABLE game (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    price DECIMAL(10, 2) CHECK (price >= 0),
    release_date DATE CHECK (release_date > '2003-09-12'),
    tags_id INT NOT NULL REFERENCES tags(id) ON DELETE CASCADE,
    publisher VARCHAR(50) NOT NULL,
    description VARCHAR(1000) NOT NULL, 
    system_requirements VARCHAR(250) NOT NULL,
    icon_url TEXT NOT NULL
);

CREATE TABLE game_media (
    id SERIAL PRIMARY KEY,
    game_id INT NOT NULL REFERENCES game(id) ON DELETE CASCADE,
    media_type VARCHAR(20) CHECK (media_type IN ('image', 'video')),
    url_media TEXT NOT NULL
);

CREATE TABLE discounts (
    id SERIAL PRIMARY KEY,
    game_id INT NOT NULL REFERENCES game(id) ON DELETE CASCADE,
    discount_percent INT NOT NULL CHECK (discount_percent > 0 AND discount_percent <= 100), -- Скидка может быть только цело численной от 0 до 100
    season VARCHAR(20) CHECK (season IN ('winter', 'spring', 'summer', 'autumn')),
    start_date TIMESTAMP NOT NULL,
    end_date TIMESTAMP NOT NULL,
    CONSTRAINT valid_dates CHECK (end_date > start_date)
);

CREATE TABLE basket (
    id SERIAL PRIMARY KEY,
    account_id INT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    game_id INT NOT NULL REFERENCES game(id) ON DELETE CASCADE,
    added_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    discounts_id INT REFERENCES discounts(id) ON DELETE SET NULL,
    CONSTRAINT unique_game_in_basket UNIQUE (account_id, game_id)
);

CREATE TABLE user_library (
    id SERIAL PRIMARY KEY,
    account_id INT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    game_id INT NOT NULL REFERENCES game(id) ON DELETE CASCADE,
    purchased_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT unique_game_in_library UNIQUE (account_id, game_id)
);
 TABLE achievements (
    id SERIAL PRIMARY KEY,
    game_id INT REFERENCES game(id) ON DELETE CASCADE,
    description VARCHAR(500) NOT NULL,
    title VARCHAR(50) NOT NULL,
    icon_url TEXT NOT NULL,
    CONSTRAINT unique_achievement_per_game UNIQUE (game_id, title) -- Это чтобы очивки не повторялись в одной игре дважды
);

CREATE TABLE wishlist (
    id SERIAL PRIMARY KEY,
    account_id INT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    game_id INT NOT NULL REFERENCES game(id) ON DELETE CASCADE,
    added_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT unique_game_in_wishlist UNIQUE (account_id, game_id)
);

CREATE TABLE orders (
    id SERIAL PRIMARY KEY,
    account_id INT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    total_price DECIMAL(10, 2) NOT NULL CHECK (total_price >= 0),
    status VARCHAR(20) NOT NULL DEFAULT 'completed' CHECK (status IN ('pending', 'completed', 'refunded')),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE reviews (
    id SERIAL PRIMARY KEY,
    game_id INT REFERENCES game(id) ON DELETE CASCADE,
    account_id INT REFERENCES accounts(id) ON DELETE CASCADE,
    review_text VARCHAR(500) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, -- Это нужно чтобы автоматически записывать дату и время 
    is_recommended BOOLEAN NOT NULL, -- Булево значение если труе то лайк вверх если фелсе то вниз(круть)
    CONSTRAINT unique_review_per_game UNIQUE (account_id, game_id) 
);

CREATE TABLE game_outside_the_store (
    id SERIAL PRIMARY KEY,
    game_id INT REFERENCES game(id) ON DELETE CASCADE,
    tags_id INT REFERENCES tags(id) ON DELETE CASCADE
);

CREATE TABLE game_inside_the_store (
    id SERIAL PRIMARY KEY,
    game_id INT REFERENCES game(id) ON DELETE CASCADE,
    tags_id INT REFERENCES tags(id) ON DELETE CASCADE,
    CONSTRAINT unique_inside_store UNIQUE (game_id, tags_id) 
);

CREATE TABLE game_tags (
    game_id INT REFERENCES game(id) ON DELETE CASCADE,
    tag_id INT REFERENCES tags(id) ON DELETE CASCADE,
    PRIMARY KEY (game_id, tag_id)
);

CREATE TABLE store (
    id SERIAL PRIMARY KEY,
    game_id INT REFERENCES game(id) ON DELETE CASCADE,
    game_outside_the_store_id INT REFERENCES game_outside_the_store(id) ON DELETE CASCADE,
    game_inside_the_store_id INT REFERENCES game_inside_the_store(id) ON DELETE CASCADE,
    accounts_id INT REFERENCES accounts(id) ON DELETE CASCADE,
    CONSTRAINT unique_store_entry UNIQUE (game_id, game_outside_the_store_id, game_inside_the_store_id)
);

CREATE TABLE about_steam (
    id SERIAL PRIMARY KEY,
    store_id INT REFERENCES store(id) ON DELETE CASCADE,
    content TEXT
);

CREATE TABLE steam_subscriber_agreement (
    id SERIAL PRIMARY KEY,
    store_id INT REFERENCES store(id) ON DELETE CASCADE,
    content TEXT
);

CREATE TABLE steamworks (
    id SERIAL PRIMARY KEY,
    store_id INT REFERENCES store(id) ON DELETE CASCADE,
    content TEXT
);

CREATE TABLE distribution_on_steam (
    id SERIAL PRIMARY KEY,
    store_id INT REFERENCES store(id) ON DELETE CASCADE,
    content TEXT
);

CREATE TABLE gift_cards (
    id SERIAL PRIMARY KEY,
    store_id INT REFERENCES store(id) ON DELETE CASCADE,
    content TEXT
);

CREATE TABLE about_valve (
    id SERIAL PRIMARY KEY,
    store_id INT REFERENCES store(id) ON DELETE CASCADE,
    content TEXT
);

CREATE TABLE jobs (
    id SERIAL PRIMARY KEY,
    store_id INT REFERENCES store(id) ON DELETE CASCADE,
    content TEXT
);

CREATE TABLE hardware (
    id SERIAL PRIMARY KEY,
    store_id INT REFERENCES store(id) ON DELETE CASCADE,
    content TEXT
);

CREATE TABLE recycling (
    id SERIAL PRIMARY KEY,
    store_id INT REFERENCES store(id) ON DELETE CASCADE,
    content TEXT
);

CREATE TABLE privacy_policy (
    id SERIAL PRIMARY KEY,
    store_id INT REFERENCES store(id) ON DELETE CASCADE,
    content TEXT
);

CREATE TABLE accessibility (
    id SERIAL PRIMARY KEY,
    store_id INT REFERENCES store(id) ON DELETE CASCADE,
    content TEXT
);

CREATE TABLE legal (
    id SERIAL PRIMARY KEY,
    store_id INT REFERENCES store(id) ON DELETE CASCADE,
    content TEXT
);

CREATE TABLE cookies (
    id SERIAL PRIMARY KEY,
    store_id INT REFERENCES store(id) ON DELETE CASCADE,
    content TEXT
);

CREATE TABLE refunds (
    id SERIAL PRIMARY KEY,
    store_id INT REFERENCES store(id) ON DELETE CASCADE,
    content TEXT
);

CREATE TABLE install_steam (
    id SERIAL PRIMARY KEY,
    store_id INT REFERENCES store(id) ON DELETE CASCADE,
    content TEXT
);

CREATE TABLE mobile_apps (
    id SERIAL PRIMARY KEY,
    store_id INT REFERENCES store(id) ON DELETE CASCADE,
    content TEXT
);

CREATE TABLE support (
    id SERIAL PRIMARY KEY,
    store_id INT REFERENCES store(id) ON DELETE CASCADE,
    content TEXT
);

CREATE TABLE my_account (
    id SERIAL PRIMARY KEY,
    store_id INT REFERENCES store(id) ON DELETE CASCADE,
    content TEXT
);

--ЭТО ЗАПОЛНЕНИЕ 


-- 1. Аккаунты (триггер сам зашифрует пароли!)
INSERT INTO accounts (username, balance, email, password_hash, status) VALUES
('Stervar', 2500.00, 'stervar@mail.ru', 'MySecretPass123', 'active'),
('GabeNewell', 99999.99, 'gaben@valvesoftware.com', 'HalfLife3Confirmed', 'active'),
('Cheater228', 0.00, 'banned@mail.ru', 'qwerty123', 'blocked');

-- 2. Теги
INSERT INTO tags (name) VALUES
('Шутер'),
('Автоматизация'),
('Выживание'),
('Песочница'),
('Стратегия');

-- 3. Игры
INSERT INTO game (name, price, release_date, tags_id, publisher, description, system_requirements, icon_url) VALUES
('Counter-Strike 2', 0.00, '2023-09-27', 1, 'Valve', 'Легендарный тактический шутер от первого лица.', 'OS: Windows 10, RAM: 8 GB, GPU: GTX 1060', 'https://example.com'),
('Factorio', 1200.00, '2020-08-14', 2, 'Wube Software', 'Стройте и обслуживайте огромные автоматизированные фабрики на чужой планете.', 'OS: Windows 10, RAM: 4 GB, GPU: DirectX 10.1', 'https://example.com'),
('Terraria', 385.00, '2011-05-16', 3, 'Re-Logic', 'Копайте, сражайтесь, исследуйте, стройте в двумерном мире приключений.', 'OS: Windows 7/10, RAM: 2.5 GB, GPU: 128 MB', 'https://example.com');

-- 4. Медиафайлы (скриншоты и трейлеры)
INSERT INTO game_media (game_id, media_type, url_media) VALUES
(1, 'video', 'https://example.com'),
(1, 'image', 'https://example.com'),
(2, 'image', 'https://example.com'),
(3, 'image', 'https://example.com');

-- 5. Скидки
INSERT INTO discounts (game_id, discount_percent, season, start_date, end_date) VALUES
(3, 50, 'autumn', '2026-11-01 00:00:00', '2026-12-01 23:59:59');

-- 6. Достижения
INSERT INTO achievements (game_id, title, description, icon_url) VALUES
(2, 'Автоматизация всего', 'Создайте первый автоматический сборочный автомат.', 'https://example.com'),
(2, 'Дымящиеся трубы', 'Вызовите первое нападение кусак из-за загрязнения.', 'https://example.com'),
(3, 'Древоруб', 'Срубите своё первое дерево.', 'https://example.com');

-- 7. Дополнительные теги для игр
INSERT INTO game_tags (game_id, tag_id) VALUES
(1, 1),
(2, 2), (2, 5),
(3, 3), (3, 4);

-- 8. Библиотека купленных игр (user_library)
INSERT INTO user_library (account_id, game_id) VALUES
(1, 1), 
(1, 2); 

-- 9. Корзина (basket) и Список желаемого (wishlist)
INSERT INTO basket (account_id, game_id, discounts_id) VALUES
(1, 3, 1); 

INSERT INTO wishlist (account_id, game_id) VALUES
(2, 2); 

-- 10. История заказов (orders)
INSERT INTO orders (account_id, total_price, status) VALUES
(1, 1200.00, 'completed');

-- 11. Отзывы
INSERT INTO reviews (game_id, account_id, review_text, is_recommended) VALUES
(2, 1, 'Зашёл на 15 минут перед сном, вышел в 4 утра. Лучшая игра про заводы!', TRUE),
(1, 2, 'Отличная игра, рекомендую всем!', TRUE);

-- 12. Витрина и карточка игры (твои таблицы)
INSERT INTO game_outside_the_store (game_id, tags_id) VALUES
(1, 1), (2, 2), (3, 3);

INSERT INTO game_inside_the_store (game_id, tags_id) VALUES
(1, 1), (2, 2), (3, 3);

INSERT INTO store (game_id, game_outside_the_store_id, game_inside_the_store_id, accounts_id) VALUES
(1, 1, 1, 1),
(2, 2, 2, 1),
(3, 3, 3, 1);

-- 13. Информационные разделы футера
INSERT INTO about_steam (store_id, content) VALUES (1, 'Steam — идеальное место для игр, их обсуждения и создания.');
INSERT INTO steam_subscriber_agreement (store_id, content) VALUES (1, 'Текст соглашения подписчика Steam...');
INSERT INTO steamworks (store_id, content) VALUES (1, 'Инструменты и сервисы для разработчиков игр в Steam.');
INSERT INTO distribution_on_steam (store_id, content) VALUES (1, 'Правила публикации и распространения игр в магазине.');
INSERT INTO gift_cards (store_id, content) VALUES (1, 'Подарите друзьям доступ к тысячам игр.');
INSERT INTO about_valve (store_id, content) VALUES (1, 'Мы создаём игры, Steam и игровое оборудование.');
INSERT INTO jobs (store_id, content) VALUES (1, 'Открытые вакансии в Valve.');
INSERT INTO hardware (store_id, content) VALUES (1, 'Steam Deck, Valve Index и другие устройства.');
INSERT INTO recycling (store_id, content) VALUES (1, 'Программа утилизации оборудования Valve.');
INSERT INTO privacy_policy (store_id, content) VALUES (1, 'Политика конфиденциальности пользователей.');
INSERT INTO accessibility (store_id, content) VALUES (1, 'Стандарты доступности платформы.');
INSERT INTO legal (store_id, content) VALUES (1, 'Правовая информация и товарные знаки.');
INSERT INTO cookies (store_id, content) VALUES (1, 'Настройки использования файлов cookie.');
INSERT INTO refunds (store_id, content) VALUES (1, 'Вы можете вернуть средства за игру в течение 14 дней, если провели в ней менее 2 часов.');
INSERT INTO install_steam (store_id, content) VALUES (1, 'Скачать клиент Steam для Windows, macOS и Linux.');
INSERT INTO mobile_apps (store_id, content) VALUES (1, 'Мобильное приложение Steam и Steam Guard.');
INSERT INTO support (store_id, content) VALUES (1, 'Служба поддержки Steam.');
INSERT INTO my_account (store_id, content) VALUES (1, 'Управление настройками и безопасностью аккаунта.');


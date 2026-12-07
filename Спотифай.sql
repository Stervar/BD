create schema if not exists public;
set search_path to public;

drop function if exists verify_user_password(text, text) cascade;
drop table if exists favorite_playlists cascade;
drop table if exists playlist_items cascade;
drop table if exists playlists cascade;
drop table if exists favorites cascade;
drop table if exists content_tags cascade;
drop table if exists content cascade;
drop table if exists authors cascade;
drop table if exists tags cascade;
drop table if exists user_security cascade;
drop table if exists users cascade;
drop function if exists hash_user_password() cascade;
drop function if exists set_updated_at() cascade;

create extension if not exists pgcrypto schema public;

create table users (
    id bigint generated always as identity primary key,
    username varchar(30) not null check (username ~ '^[a-za-z0-9_]{4,30}$'),
    full_name varchar(100),
    avatar_url text,
    bio varchar(300),
    country_code varchar(2) check (country_code ~ '^[a-z]{2}$'),
    balance decimal(10, 2) not null default 0 check (balance >= 0),
    status varchar(20) not null default 'active' check (status in ('active', 'blocked', 'deleted')),
    role varchar(20) not null default 'user' check (role in ('user', 'moderator', 'admin')),
    created_at timestamptz not null default current_timestamp,
    updated_at timestamptz not null default current_timestamp
);

create unique index idx_users_username_lower on users (lower(username));

create table user_security (
    user_id bigint primary key references users(id) on delete cascade,
    email varchar(255) not null check (email ~* '^.+@.+\..+$'),
    password_hash varchar(255) not null check (length(trim(password_hash)) >= 50),
    is_email_verified boolean not null default false,
    failed_login_attempts smallint not null default 0 check (failed_login_attempts >= 0),
    locked_until timestamptz,
    last_login_at timestamptz,
    updated_at timestamptz not null default current_timestamp
);

create unique index idx_user_security_email_lower on user_security (lower(email));

create table tags (
    id bigint generated always as identity primary key,
    name varchar(40) not null unique
);

create table authors (
    id bigint generated always as identity primary key,
    name varchar(100) not null unique,
    avatar_url text,
    is_verified boolean not null default false,
    created_at timestamptz not null default current_timestamp
);

create table content (
    id bigint generated always as identity primary key,
    author_id bigint not null references authors(id) on delete cascade,
    content_type varchar(20) not null check (content_type in ('song', 'podcast', 'audiobook', 'course')),
    title varchar(150) not null,
    release_date date check (release_date > '1700-01-01'),
    duration_seconds int not null default 180 check (duration_seconds > 0),
    audio_url text,
    plays_count bigint not null default 0 check (plays_count >= 0),
    created_at timestamptz not null default current_timestamp
);

create table content_tags (
    content_id bigint not null references content(id) on delete cascade,
    tag_id bigint not null references tags(id) on delete cascade,
    primary key (content_id, tag_id)
);

create table favorites (
    user_id bigint not null references users(id) on delete cascade,
    content_id bigint not null references content(id) on delete cascade,
    added_at timestamptz not null default current_timestamp,
    primary key (user_id, content_id)
);

create table playlists (
    id bigint generated always as identity primary key,
    user_id bigint not null references users(id) on delete cascade,
    title varchar(100) not null,
    is_public boolean not null default true,
    created_at timestamptz not null default current_timestamp,
    updated_at timestamptz not null default current_timestamp
);

create table playlist_items (
    playlist_id bigint not null references playlists(id) on delete cascade,
    content_id bigint not null references content(id) on delete cascade,
    added_at timestamptz not null default current_timestamp,
    primary key (playlist_id, content_id)
);

create table favorite_playlists (
    user_id bigint not null references users(id) on delete cascade,
    playlist_id bigint not null references playlists(id) on delete cascade,
    added_at timestamptz not null default current_timestamp,
    primary key (user_id, playlist_id)
);

create or replace function set_updated_at()
returns trigger as $$
begin
    new.updated_at := current_timestamp;
    return new;
end;
$$ language plpgsql;

create trigger trg_users_updated_at
before update on users
for each row
execute function set_updated_at();

create trigger trg_user_security_updated_at
before update on user_security
for each row
execute function set_updated_at();

create trigger trg_playlists_updated_at
before update on playlists
for each row
execute function set_updated_at();

create or replace function hash_user_password()
returns trigger as $$
begin
    if new.password_hash ~ '^\$2[aby]\$\d{2}\$[./a-za-z0-9]{53}$' then
        return new;
    end if;

    if new.password_hash is null or length(new.password_hash) < 8 then
        raise exception 'пароль должен содержать минимум 8 символов';
    end if;

    if octet_length(new.password_hash) > 72 then
        raise exception 'пароль слишком длинный (максимум 72 байта)';
    end if;

    if new.password_hash !~ '[a-za-zа-яа-я]' or new.password_hash !~ '[0-9]' then
        raise exception 'пароль должен содержать хотя бы одну букву и одну цифру';
    end if;

    new.password_hash := crypt(new.password_hash, gen_salt('bf', 12));

    if tg_op = 'update' then
        new.failed_login_attempts := 0;
        new.locked_until := null;
    end if;

    return new;
end;
$$ language plpgsql;

create trigger trg_hash_password
before insert or update of password_hash on user_security
for each row
execute function hash_user_password();

create or replace function verify_user_password(p_login text, p_password text)
returns boolean as $$
declare
    v_hash text;
begin
    select s.password_hash into v_hash
    from user_security s
    join users u on u.id = s.user_id
    where lower(s.email) = lower(p_login) or lower(u.username) = lower(p_login);

    if v_hash is null then
        return false;
    end if;

    return (v_hash = crypt(p_password, v_hash));
end;
$$ language plpgsql security definer;















--Это доп скриптов добавить


drop table if exists author_follows cascade;
drop table if exists user_subscriptions cascade;
drop table if exists subscriptions cascade;

create table subscriptions (
    id bigint generated always as identity primary key,
    name varchar(50) not null unique,
    price decimal(10, 2) not null default 0 check (price >= 0),
    duration_days int not null default 30 check (duration_days > 0),
    max_accounts smallint not null default 1 check (max_accounts >= 1)
);

create table user_subscriptions (
    id bigint generated always as identity primary key,
    user_id bigint not null references users(id) on delete cascade,
    subscription_id bigint not null references subscriptions(id) on delete restrict,
    starts_at timestamptz not null default current_timestamp,
    expires_at timestamptz not null,
    is_auto_renew boolean not null default true,
    status varchar(20) not null default 'active' check (status in ('active', 'expired', 'canceled'))
);

create table author_follows (
    user_id bigint not null references users(id) on delete cascade,
    author_id bigint not null references authors(id) on delete cascade,
    followed_at timestamptz not null default current_timestamp,
    primary key (user_id, author_id)
);









--Заполнение

truncate table 
    author_follows,
    user_subscriptions,
    subscriptions,
    favorite_playlists,
    playlist_items,
    playlists,
    favorites,
    content_tags,
    content,
    authors,
    tags,
    user_security,
    users
restart identity cascade;

insert into subscriptions (name, price, duration_days, max_accounts) values
('free', 0.00, 30, 1),
('student', 99.00, 30, 1),
('individual', 199.00, 30, 1),
('duo', 269.00, 30, 2),
('family', 329.00, 30, 6);

insert into users (username, full_name, avatar_url, bio, country_code, balance, status, role) values
('vadim_dev', 'вадим габеркорн', 'https://spotify.clone', 'пишу код и слушаю фонк', 'ru', 1500.00, 'active', 'admin'),
('alex_music', 'алексей смирнов', 'https://spotify.clone', 'меломан и гитарист', 'ru', 450.00, 'active', 'user'),
('kate_vibe', 'екатерина волкова', 'https://spotify.clone', 'люблю инди и подкасты перед сном', 'ru', 800.00, 'active', 'moderator'),
('max_power', 'максим орлов', 'https://spotify.clone', 'спортзал и тяжелый рок', 'by', 120.00, 'active', 'user'),
('elena_star', 'елена соколова', 'https://spotify.clone', 'изучаю программирование по аудиокурсам', 'kz', 2300.00, 'active', 'user'),
('dima_chill', 'дмитрий морозов', 'https://spotify.clone', 'лоуфай для учебы', 'ru', 0.00, 'active', 'user'),
('anna_books', 'анна новикова', 'https://spotify.clone', 'аудиокниги в дороге', 'de', 600.00, 'active', 'user'),
('igor_gamer', 'игорь лебедев', 'https://spotify.clone', 'саундтреки из игр и синтвейв', 'ru', 350.00, 'blocked', 'user'),
('sofia_art', 'софия козлова', 'https://spotify.clone', 'рисую под джаз', 'us', 990.00, 'active', 'user'),
('roman_tech', 'роман павлов', 'https://spotify.clone', 'подкасты про it и стартапы', 'ru', 500.00, 'active', 'user'),
('artem_beat', 'артем кузнецов', 'https://spotify.clone', 'делаю биты по ночам', 'ru', 750.00, 'active', 'user'),
('maria_jazz', 'мария попова', 'https://spotify.clone', 'вечерний джаз и винил', 'ru', 1200.00, 'active', 'user'),
('denis_code', 'денис васильев', 'https://spotify.clone', 'бэкенд разработчик на go и sql', 'by', 3400.00, 'active', 'moderator'),
('olga_fit', 'ольга петрова', 'https://spotify.clone', 'бег под электронную музыку', 'kz', 250.00, 'active', 'user'),
('nikita_rock', 'никита соколов', 'https://spotify.clone', 'классика русского и зарубежного рока', 'ru', 50.00, 'active', 'user'),
('sveta_mind', 'светлана михайлова', 'https://spotify.clone', 'подкасты по психологии и саморазвитию', 'ru', 890.00, 'active', 'user'),
('pavel_sci', 'павел федоров', 'https://spotify.clone', 'научпоп и аудиокниги про космос', 'de', 1600.00, 'active', 'user'),
('vika_pop', 'виктория морозова', 'https://spotify.clone', 'танцевальные хиты 2020-х', 'ru', 310.00, 'active', 'user'),
('anton_cyber', 'антон волков', 'https://spotify.clone', 'киберпанк синтвейв и игры', 'us', 420.00, 'active', 'user'),
('dasha_study', 'дарья алексеева', 'https://spotify.clone', 'учусь под эмбиент и лоуфай', 'ru', 199.00, 'active', 'user'),
('kirill_bass', 'кирилл лебедев', 'https://spotify.clone', 'машина и жесткий фонк', 'ru', 950.00, 'active', 'user'),
('alina_art', 'алина семеновa', 'https://spotify.clone', 'иллюстратор инди-музыка', 'am', 640.00, 'active', 'user'),
('sergey_pro', 'сергей егоров', 'https://spotify.clone', 'курсы по архитектуре и девопсу', 'ru', 5000.00, 'active', 'admin'),
('nina_book', 'нина козлова', 'https://spotify.clone', 'классическая литература в аудио', 'by', 150.00, 'blocked', 'user'),
('timur_chill', 'тимур галимов', 'https://spotify.clone', 'расслабляющая музыка после работы', 'kz', 720.00, 'active', 'user'),
('katya_kpop', 'екатерина захарова', 'https://spotify.clone', 'поп и танцевальные треки', 'ru', 410.00, 'active', 'user'),
('vlad_metal', 'владислав борисов', 'https://spotify.clone', 'тяжелый метал и панк', 'ru', 0.00, 'active', 'user'),
('polina_ux', 'полина макарова', 'https://spotify.clone', 'дизайн интерфейсов под чиллхоп', 'ge', 1100.00, 'active', 'user'),
('egor_auto', 'егор никитин', 'https://spotify.clone', 'в дороге всегда с подкастами', 'ru', 280.00, 'active', 'user'),
('liza_dream', 'елизавета орлова', 'https://spotify.clone', 'инди-поп и акустика', 'ru', 530.00, 'active', 'user');

insert into user_security (user_id, email, password_hash, is_email_verified, failed_login_attempts, last_login_at) values
(1, 'vadim@example.com', 'VadimPass123', true, 0, current_timestamp - interval '1 hour'),
(2, 'alex@example.com', 'AlexPass123', true, 0, current_timestamp - interval '3 hours'),
(3, 'kate@example.com', 'KatePass123', true, 0, current_timestamp - interval '1 day'),
(4, 'max@example.com', 'MaxPass123', false, 1, current_timestamp - interval '5 days'),
(5, 'elena@example.com', 'ElenaPass123', true, 0, current_timestamp - interval '2 hours'),
(6, 'dima@example.com', 'DimaPass123', true, 0, current_timestamp - interval '12 hours'),
(7, 'anna@example.com', 'AnnaPass123', true, 0, current_timestamp - interval '4 days'),
(8, 'igor@example.com', 'IgorPass123', false, 3, current_timestamp - interval '10 days'),
(9, 'sofia@example.com', 'SofiaPass123', true, 0, current_timestamp - interval '30 minutes'),
(10, 'roman@example.com', 'RomanPass123', true, 0, current_timestamp - interval '6 hours'),
(11, 'artem@example.com', 'ArtemPass123', true, 0, current_timestamp - interval '2 hours'),
(12, 'maria@example.com', 'MariaPass123', true, 0, current_timestamp - interval '5 hours'),
(13, 'denis@example.com', 'DenisPass123', true, 0, current_timestamp - interval '15 minutes'),
(14, 'olga@example.com', 'OlgaPass123', false, 2, current_timestamp - interval '3 days'),
(15, 'nikita@example.com', 'NikitaPass123', true, 0, current_timestamp - interval '8 hours'),
(16, 'sveta@example.com', 'SvetaPass123', true, 0, current_timestamp - interval '40 minutes'),
(17, 'pavel@example.com', 'PavelPass123', true, 0, current_timestamp - interval '1 day'),
(18, 'vika@example.com', 'VikaPass123', false, 0, current_timestamp - interval '6 days'),
(19, 'anton@example.com', 'AntonPass123', true, 1, current_timestamp - interval '4 hours'),
(20, 'dasha@example.com', 'DashaPass123', true, 0, current_timestamp - interval '50 minutes'),
(21, 'kirill@example.com', 'KirillPass123', true, 0, current_timestamp - interval '7 hours'),
(22, 'alina@example.com', 'AlinaPass123', true, 0, current_timestamp - interval '2 days'),
(23, 'sergey@example.com', 'SergeyPass123', true, 0, current_timestamp - interval '10 minutes'),
(24, 'nina@example.com', 'NinaPass123', false, 4, current_timestamp - interval '14 days'),
(25, 'timur@example.com', 'TimurPass123', true, 0, current_timestamp - interval '9 hours'),
(26, 'katya@example.com', 'KatyaPass123', true, 0, current_timestamp - interval '3 hours'),
(27, 'vlad@example.com', 'VladPass123', false, 1, current_timestamp - interval '7 days'),
(28, 'polina@example.com', 'PolinaPass123', true, 0, current_timestamp - interval '1 hour'),
(29, 'egor@example.com', 'EgorPass123', true, 0, current_timestamp - interval '11 hours'),
(30, 'liza@example.com', 'LizaPass123', true, 0, current_timestamp - interval '20 minutes');

insert into user_subscriptions (user_id, subscription_id, starts_at, expires_at, is_auto_renew, status) values
(1, 3, current_timestamp - interval '10 days', current_timestamp + interval '20 days', true, 'active'),
(2, 2, current_timestamp - interval '5 days', current_timestamp + interval '25 days', true, 'active'),
(3, 4, current_timestamp - interval '15 days', current_timestamp + interval '15 days', true, 'active'),
(4, 1, current_timestamp - interval '20 days', current_timestamp + interval '10 days', false, 'active'),
(5, 5, current_timestamp - interval '2 days', current_timestamp + interval '28 days', true, 'active'),
(6, 1, current_timestamp - interval '29 days', current_timestamp + interval '1 day', false, 'active'),
(7, 3, current_timestamp - interval '40 days', current_timestamp - interval '10 days', false, 'expired'),
(8, 2, current_timestamp - interval '25 days', current_timestamp - interval '5 days', false, 'canceled'),
(9, 3, current_timestamp - interval '12 days', current_timestamp + interval '18 days', true, 'active'),
(10, 2, current_timestamp - interval '8 days', current_timestamp + interval '22 days', true, 'active'),
(11, 3, current_timestamp - interval '4 days', current_timestamp + interval '26 days', true, 'active'),
(12, 4, current_timestamp - interval '18 days', current_timestamp + interval '12 days', true, 'active'),
(13, 5, current_timestamp - interval '1 day', current_timestamp + interval '29 days', true, 'active'),
(14, 2, current_timestamp - interval '14 days', current_timestamp + interval '16 days', false, 'active'),
(15, 1, current_timestamp - interval '25 days', current_timestamp + interval '5 days', false, 'active'),
(16, 3, current_timestamp - interval '7 days', current_timestamp + interval '23 days', true, 'active'),
(17, 5, current_timestamp - interval '11 days', current_timestamp + interval '19 days', true, 'active'),
(18, 2, current_timestamp - interval '35 days', current_timestamp - interval '5 days', false, 'expired'),
(19, 3, current_timestamp - interval '9 days', current_timestamp + interval '21 days', true, 'active'),
(20, 2, current_timestamp - interval '3 days', current_timestamp + interval '27 days', true, 'active'),
(21, 4, current_timestamp - interval '22 days', current_timestamp + interval '8 days', true, 'active'),
(22, 3, current_timestamp - interval '16 days', current_timestamp + interval '14 days', false, 'active'),
(23, 5, current_timestamp - interval '6 days', current_timestamp + interval '24 days', true, 'active'),
(24, 1, current_timestamp - interval '50 days', current_timestamp - interval '20 days', false, 'canceled'),
(25, 3, current_timestamp - interval '13 days', current_timestamp + interval '17 days', true, 'active'),
(26, 2, current_timestamp - interval '19 days', current_timestamp + interval '11 days', true, 'active'),
(27, 1, current_timestamp - interval '28 days', current_timestamp + interval '2 days', false, 'active'),
(28, 4, current_timestamp - interval '5 days', current_timestamp + interval '25 days', true, 'active'),
(29, 3, current_timestamp - interval '32 days', current_timestamp - interval '2 days', false, 'expired'),
(30, 2, current_timestamp - interval '10 days', current_timestamp + interval '20 days', true, 'active');

insert into tags (name) values
('рок'),
('поп'),
('хип-хоп'),
('фонк'),
('электроника'),
('джаз'),
('лоуфай'),
('инди'),
('it и технологии'),
('психология'),
('фантастика'),
('программирование'),
('синтвейв'),
('классика'),
('бизнес'),
('метал'),
('панк'),
('эмбиент'),
('научпоп'),
('космос'),
('история'),
('дизайн'),
('саморазвитие'),
('акустика'),
('танцевальная'),
('саундтреки'),
('медитация'),
('стартапы'),
('киберпанк'),
('литература'),
('рэп'),
('блюз'),
('соул'),
('фанк'),
('техно'),
('хаус'),
('транс'),
('драм-н-бэйс'),
('дабстеп'),
('регги'),
('фолк'),
('кантри'),
('шансон'),
('альтернатива'),
('гранж');

insert into authors (name, avatar_url, is_verified) values
('kordhell', 'https://spotify.clone', true),
('король и шут', 'https://spotify.clone', true),
('дафт панк', 'https://spotify.clone', true),
('kuji podcast', 'https://spotify.clone', true),
('сергей лукьяненко', 'https://spotify.clone', true),
('академия кода', 'https://spotify.clone', true),
('lofi girl', 'https://spotify.clone', true),
('кино', 'https://spotify.clone', true),
('подкаст лайфхакера', 'https://spotify.clone', false),
('carpenter brut', 'https://spotify.clone', true),
('ghostemane', 'https://spotify.clone', true),
('би-2', 'https://spotify.clone', true),
('hans zimmer', 'https://spotify.clone', true),
('арзамас', 'https://spotify.clone', true),
('братья стругацкие', 'https://spotify.clone', true),
('яндекс практикум', 'https://spotify.clone', true),
('chillhop music', 'https://spotify.clone', true),
('сплин', 'https://spotify.clone', true),
('ted talks на русском', 'https://spotify.clone', true),
('pertubator', 'https://spotify.clone', true),
('the weeknd', 'https://spotify.clone', true),
('земфира', 'https://spotify.clone', true),
('владимир сурдин', 'https://spotify.clone', true),
('михаил булгаков', 'https://spotify.clone', true),
('школа дизайна', 'https://spotify.clone', false),
('dvrst', 'https://spotify.clone', true),
('oxxxymiron', 'https://spotify.clone', true),
('скриптонит', 'https://spotify.clone', true),
('miyagi & эндшпиль', 'https://spotify.clone', true),
('linkin park', 'https://spotify.clone', true);

insert into content (author_id, content_type, title, release_date, duration_seconds, audio_url, plays_count) values
(1, 'song', 'murder in my mind', '2022-01-21', 145, 'https://spotify.clone', 1540000),
(1, 'song', 'live another day', '2021-10-15', 134, 'https://spotify.clone', 980000),
(2, 'song', 'лесник', '1997-05-10', 191, 'https://spotify.clone', 3200000),
(2, 'song', 'кукла колдуна', '1998-09-01', 202, 'https://spotify.clone', 4100000),
(3, 'song', 'get lucky', '2013-04-19', 248, 'https://spotify.clone', 2800000),
(3, 'song', 'around the world', '1997-03-17', 429, 'https://spotify.clone', 1900000),
(8, 'song', 'группа крови', '1988-01-05', 285, 'https://spotify.clone', 5000000),
(8, 'song', 'перемен', '1989-06-12', 295, 'https://spotify.clone', 4700000),
(10, 'song', 'turbo killer', '2016-02-01', 208, 'https://spotify.clone', 1120000),
(7, 'song', 'midnight study', '2023-11-10', 160, 'https://spotify.clone', 890000),
(4, 'podcast', 'будущее нейросетей и роботов', '2025-03-14', 4200, 'https://spotify.clone', 125000),
(4, 'podcast', 'как устроена память человека', '2025-05-20', 3900, 'https://spotify.clone', 98000),
(9, 'podcast', 'как не выгореть на работе и учебе', '2025-08-02', 1800, 'https://spotify.clone', 54000),
(9, 'podcast', 'секреты продуктивного утра', '2025-09-11', 1500, 'https://spotify.clone', 43000),
(5, 'audiobook', 'ночной дозор глава 1', '2004-07-08', 7200, 'https://spotify.clone', 310000),
(5, 'audiobook', 'лабиринт отражений', '2006-11-22', 14400, 'https://spotify.clone', 275000),
(6, 'course', 'основы sql и проектирования бд', '2024-09-01', 5400, 'https://spotify.clone', 85000),
(6, 'course', 'алгоритмы и структуры данных на пальцах', '2024-10-15', 6300, 'https://spotify.clone', 72000),
(6, 'course', 'архитектура современных приложений', '2025-01-20', 4800, 'https://spotify.clone', 61000),
(7, 'song', 'rainy window', '2024-02-14', 152, 'https://spotify.clone', 940000),
(11, 'song', 'mercury retrograd', '2017-09-12', 124, 'https://spotify.clone', 2400000),
(11, 'song', 'fed up', '2020-10-21', 151, 'https://spotify.clone', 1850000),
(12, 'song', 'полковнику никто не пишет', '2000-04-10', 294, 'https://spotify.clone', 3900000),
(12, 'song', 'серебро', '2000-04-10', 268, 'https://spotify.clone', 2700000),
(13, 'song', 'time', '2010-07-13', 275, 'https://spotify.clone', 6200000),
(13, 'song', 'cornfield chase', '2014-11-17', 126, 'https://spotify.clone', 5800000),
(18, 'song', 'выхода нет', '1998-05-15', 225, 'https://spotify.clone', 4400000),
(18, 'song', 'орбит без сахара', '1998-05-15', 138, 'https://spotify.clone', 3100000),
(20, 'song', 'future club', '2014-06-17', 289, 'https://spotify.clone', 1340000),
(17, 'song', 'morning coffee', '2023-03-01', 142, 'https://spotify.clone', 780000),
(14, 'podcast', 'история древнего рима за час', '2024-04-12', 3600, 'https://spotify.clone', 210000),
(14, 'podcast', 'как жили в средневековье', '2024-07-19', 3200, 'https://spotify.clone', 185000),
(19, 'podcast', 'сила привычек и дисциплины', '2025-01-15', 1400, 'https://spotify.clone', 310000),
(19, 'podcast', 'как работает креативность', '2025-02-22', 1650, 'https://spotify.clone', 240000),
(15, 'audiobook', 'пикник на обочине', '1972-01-01', 18000, 'https://spotify.clone', 640000),
(15, 'audiobook', 'трудно быть богом', '1964-01-01', 21600, 'https://spotify.clone', 590000),
(16, 'course', 'python разработчик с нуля', '2024-11-01', 10800, 'https://spotify.clone', 195000),
(16, 'course', 'основы linux и командной строки', '2025-01-10', 7200, 'https://spotify.clone', 140000),
(16, 'course', 'алгоритмы для собеседований', '2025-04-15', 8100, 'https://spotify.clone', 115000),
(17, 'song', 'late night bus', '2023-08-19', 158, 'https://spotify.clone', 690000),
(21, 'song', 'blinding lights', '2019-11-29', 200, 'https://spotify.clone', 9500000),
(21, 'song', 'starboy', '2016-09-21', 230, 'https://spotify.clone', 8200000),
(22, 'song', 'искала', '2000-03-28', 214, 'https://spotify.clone', 3600000),
(22, 'song', 'ариведерчи', '1999-05-10', 168, 'https://spotify.clone', 3300000),
(26, 'song', 'close eyes', '2021-05-25', 132, 'https://spotify.clone', 7400000),
(27, 'song', 'город под подошвой', '2015-09-21', 246, 'https://spotify.clone', 6800000),
(28, 'song', 'цепи', '2017-05-24', 210, 'https://spotify.clone', 4900000),
(29, 'song', 'там ревели горы', '2020-07-17', 235, 'https://spotify.clone', 7100000),
(30, 'song', 'numb', '2003-03-25', 187, 'https://spotify.clone', 8900000),
(30, 'song', 'in the end', '2000-10-24', 216, 'https://spotify.clone', 9200000),
(23, 'podcast', 'тайны черных дыр и галактик', '2025-04-05', 4500, 'https://spotify.clone', 420000),
(23, 'podcast', 'есть ли жизнь на марсе', '2025-06-18', 3800, 'https://spotify.clone', 390000),
(4, 'podcast', 'теория симуляции и квантовый мир', '2025-10-01', 4800, 'https://spotify.clone', 510000),
(9, 'podcast', 'финансовая грамотность для начинающих', '2025-11-12', 2100, 'https://spotify.clone', 145000),
(24, 'audiobook', 'мастер и маргарита часть 1', '1967-01-01', 25200, 'https://spotify.clone', 880000),
(24, 'audiobook', 'собачье сердце', '1925-01-01', 10800, 'https://spotify.clone', 730000),
(25, 'course', 'ux ui дизайн и прототипирование', '2024-12-05', 8400, 'https://spotify.clone', 110000),
(25, 'course', 'типографика и композиция', '2025-02-14', 5400, 'https://spotify.clone', 92000),
(6, 'course', 'оптимизация запросов postgresql', '2025-03-20', 6900, 'https://spotify.clone', 130000),
(7, 'song', 'snowfall in tokyo', '2024-12-20', 148, 'https://spotify.clone', 1050000);

insert into content_tags (content_id, tag_id) values
(1, 4), (1, 5), (2, 4), (3, 1), (4, 1), (5, 2), (5, 5), (6, 5), (7, 1), (8, 1),
(9, 13), (9, 5), (10, 7), (11, 9), (12, 10), (13, 10), (14, 15), (15, 11), (16, 11),
(17, 12), (17, 9), (18, 12), (19, 9), (19, 12), (20, 7), (21, 4), (21, 31), (22, 4),
(23, 1), (24, 1), (25, 26), (25, 14), (26, 26), (26, 20), (27, 1), (28, 1), (29, 13),
(29, 29), (30, 7), (31, 21), (32, 21), (33, 23), (34, 23), (35, 11), (36, 11), (37, 12),
(38, 9), (39, 12), (40, 7), (41, 2), (41, 25), (42, 2), (43, 1), (43, 8), (44, 1),
(45, 4), (46, 31), (46, 3), (47, 31), (48, 3), (48, 2), (49, 1), (49, 44), (50, 1),
(51, 19), (51, 20), (52, 19), (52, 20), (53, 9), (54, 15), (55, 30), (55, 14), (56, 30),
(57, 22), (58, 22), (59, 12), (60, 7);

insert into favorites (user_id, content_id) values
(1, 1), (1, 2), (1, 9), (1, 17), (1, 45), (1, 59),
(2, 3), (2, 4), (2, 7), (2, 23), (2, 49),
(3, 5), (3, 12), (3, 13), (3, 41), (3, 43),
(4, 3), (4, 8), (4, 9), (4, 49), (4, 50),
(5, 17), (5, 18), (5, 19), (5, 37), (5, 59),
(6, 10), (6, 20), (6, 30), (6, 40), (6, 60),
(7, 15), (7, 16), (7, 35), (7, 55), (7, 56),
(8, 1), (8, 9), (8, 25), (8, 29), (8, 45),
(9, 5), (9, 6), (9, 25), (9, 42),
(10, 11), (10, 17), (10, 53), (10, 54),
(11, 1), (11, 21), (11, 22), (11, 45),
(12, 5), (12, 25), (12, 26), (12, 42),
(13, 17), (13, 19), (13, 38), (13, 59),
(14, 5), (14, 41), (14, 42), (14, 48),
(15, 3), (15, 7), (15, 23), (15, 27), (15, 50),
(16, 12), (16, 13), (16, 33), (16, 34),
(17, 15), (17, 35), (17, 51), (17, 52),
(18, 41), (18, 42), (18, 48),
(19, 9), (19, 29), (19, 45),
(20, 10), (20, 20), (20, 30), (20, 60),
(21, 1), (21, 2), (21, 21), (21, 45),
(22, 43), (22, 44), (22, 57), (22, 58),
(23, 18), (23, 19), (23, 37), (23, 39),
(24, 16), (24, 36), (24, 55), (24, 56),
(25, 10), (25, 25), (25, 30), (25, 60),
(26, 41), (26, 42), (26, 48),
(27, 3), (27, 4), (27, 49), (27, 50),
(28, 30), (28, 40), (28, 57), (28, 58),
(29, 11), (29, 31), (29, 51), (29, 53),
(30, 43), (30, 44), (30, 60);

insert into playlists (user_id, title, is_public) values
(1, 'код и фонк', true),
(1, 'вечерний чилл', false),
(2, 'русский рок навсегда', true),
(3, 'подкасты в дорогу', true),
(5, 'учеба it', true),
(6, 'для глубокого фокуса', true),
(7, 'любимая фантастика', false),
(9, 'электроника и ретро', true),
(11, 'ночной дрифт и басы', true),
(12, 'саундтреки и атмосфера', true),
(13, 'база знаний бэкендера', true),
(14, 'бег на 10 км', true),
(15, 'классика русского рока', true),
(16, 'психология и мозг', false),
(17, 'космос и наука', true),
(18, 'главные хиты', true),
(19, 'киберпанк 2077', true),
(20, 'лоуфай для сессии', true),
(22, 'инди и вдохновение', false),
(23, 'архитектура и алгоритмы', true),
(24, 'золотая классика книг', true),
(27, 'тяжелый метал и рок', true),
(28, 'дизайн в figma', true),
(29, 'подкасты в пробках', true);

insert into playlist_items (playlist_id, content_id) values
(1, 1), (1, 2), (1, 9), (1, 45),
(2, 10), (2, 20), (2, 5), (2, 60),
(3, 3), (3, 4), (3, 7), (3, 8),
(4, 11), (4, 12), (4, 13), (4, 14),
(5, 17), (5, 18), (5, 19), (5, 37),
(6, 10), (6, 20), (6, 30), (6, 40),
(7, 15), (7, 16), (7, 35), (7, 36),
(8, 5), (8, 6), (8, 9), (8, 29),
(9, 1), (9, 21), (9, 22), (9, 45),
(10, 25), (10, 26), (10, 42),
(11, 17), (11, 38), (11, 39), (11, 59),
(12, 41), (12, 42), (12, 48), (12, 49),
(13, 23), (13, 24), (13, 27), (13, 28),
(14, 12), (14, 13), (14, 33), (14, 34),
(15, 51), (15, 52), (15, 53),
(16, 41), (16, 46), (16, 47), (16, 48),
(17, 9), (17, 29), (17, 45),
(18, 10), (18, 20), (18, 30), (18, 60),
(19, 43), (19, 44), (19, 57),
(20, 18), (20, 19), (20, 39), (20, 59),
(21, 55), (21, 56), (21, 35),
(22, 49), (22, 50), (22, 3), (22, 4),
(23, 57), (23, 58), (23, 30), (23, 40),
(24, 11), (24, 31), (24, 32), (24, 54);

insert into favorite_playlists (user_id, playlist_id) values
(1, 3), (1, 5), (1, 9), (1, 17),
(2, 1), (2, 13), (2, 22),
(3, 6), (3, 14), (3, 19),
(4, 3), (4, 13), (4, 22),
(5, 6), (5, 11), (5, 20),
(6, 2), (6, 18), (6, 23),
(8, 1), (8, 9), (8, 17),
(10, 4), (10, 5), (10, 24),
(11, 1), (11, 17),
(13, 5), (13, 20),
(15, 3), (15, 22),
(17, 7), (17, 21),
(20, 2), (20, 6),
(25, 6), (25, 10),
(28, 6), (28, 18);

insert into author_follows (user_id, author_id) values
(1, 1), (1, 6), (1, 10), (1, 26),
(2, 2), (2, 8), (2, 12), (2, 18),
(3, 4), (3, 9), (3, 21), (3, 22),
(4, 2), (4, 1), (4, 30),
(5, 6), (5, 16),
(6, 7), (6, 17),
(7, 5), (7, 15), (7, 24),
(8, 1), (8, 10), (8, 13), (8, 20),
(9, 3), (9, 13), (9, 21),
(10, 4), (10, 6), (10, 9),
(11, 1), (11, 11), (11, 26),
(12, 3), (12, 13),
(13, 6), (13, 16),
(14, 21), (14, 29),
(15, 2), (15, 8), (15, 12), (15, 18),
(16, 9), (16, 19),
(17, 15), (17, 23),
(18, 21), (18, 28), (18, 29),
(19, 10), (19, 20),
(20, 7), (20, 17),
(21, 1), (21, 11), (21, 26),
(22, 22), (22, 25),
(23, 6), (23, 16),
(24, 5), (24, 15), (24, 24),
(25, 7), (25, 13), (25, 17),
(26, 21), (26, 29),
(27, 2), (27, 30),
(28, 17), (28, 25),
(29, 4), (29, 14), (29, 23),
(30, 22), (30, 7);

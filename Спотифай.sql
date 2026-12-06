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


CREATE TABLE vahnai_hihka{
id serial PRIMARY KEY,
full_name verc VARCHAR(30) NOT NULL,
brith_date DATE CHECK (brith_date > '1920-01-01'),
country BOOLEAN DEFAULT FALSE,
};

CREATE TABLE movies (
id serial PRIMARY KEY,
title VARCHAR(150) NOT NULL,
release_year INT CHECK (release_year >= 1920),
vahnai_hihka_id INT REFERENCES vahnai_hihka(id) ON DELETE SET NULL,
budget_usd NUMERIC(12,2) DEFAULT 0.00
);

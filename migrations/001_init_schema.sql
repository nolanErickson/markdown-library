-- Core entries
CREATE TABLE entries (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    slug TEXT UNIQUE NOT NULL,          -- "git-setup", "ssh-keygen"
    title TEXT NOT NULL,
    summary TEXT,                        -- description shown on the card
    content TEXT NOT NULL,               -- full markdown body (commands, notes)
    category TEXT,                       -- "vcs", "shell", "containers"
    last_verified DATE,
    created_at TIMESTAMPTZ DEFAULT now(),
    updated_at TIMESTAMPTZ DEFAULT now(),
    search_vector TSVECTOR               -- generated column
);

-- Tags (many-to-many)
CREATE TABLE tags (
    id SERIAL PRIMARY KEY,
    name TEXT UNIQUE NOT NULL            -- "docker", "rootless"
);

CREATE TABLE entry_tags (
    entry_id UUID REFERENCES entries(id) ON DELETE CASCADE,
    tag_id INT REFERENCES tags(id) ON DELETE CASCADE,
    PRIMARY KEY (entry_id, tag_id)
);

-- OS/platform compatibility (many-to-many, seperate since its structured/filterable)
CREATE TABLE platforms (
    id SERIAL PRIMARY KEY,
    name TEXT UNIQUE NOT NULL            -- "ubuntu", "fedora", "macos", "windows"
);

CREATE TABLE entry_platforms (
    entry_id UUID REFERENCES entries(id) ON DELETE CASCADE,
    platform_id INT REFERENCES platforms(id) ON DELETE CASCADE,
    PRIMARY KEY (entry_id, platform_id)
);

-- Anonymous usage stats
CREATE TABLE entry_stats (
    entry_id UUID PRIMARY KEY REFERENCES entries(id) ON DELETE CASCADE,
    view_count BIGINT DEFAULT 0,
    copy_count BIGINT DEFAULT 0
);

-- Full-text search index
CREATE INDEX entries_search_idx ON entries USING GIN(search_vector);

-- Keep search_vector updated automatically
CREATE FUNCTION entries_search_trigger() RETURNS trigger AS $$
BEGIN
  NEW.search_vector :=
    setweight(to_tsvector('english', coalesce(NEW.title,'')), 'A') ||
    setweight(to_tsvector('english', coalesce(NEW.summary,'')), 'B') ||
    setweight(to_tsvector('english', coalesce(NEW.content,'')), 'C');
  RETURN NEW;
END
$$ LANGUAGE plpgsql;

CREATE TRIGGER entries_search_update
BEFORE INSERT OR UPDATE ON entries
FOR EACH ROW EXECUTE FUNCTION entries_search_trigger();
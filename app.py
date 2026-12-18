"""Backend REST API sederhana (catatan/notes) untuk aplikasi mobile Android.
Dipakai identik di VM dan di container supaya perbandingan adil."""
import os
import time
import psycopg2
from psycopg2.extras import RealDictCursor
from flask import Flask, jsonify, request

app = Flask(__name__)

DB = dict(
    host=os.getenv("DB_HOST", "localhost"),
    port=int(os.getenv("DB_PORT", "5432")),
    dbname=os.getenv("DB_NAME", "notesdb"),
    user=os.getenv("DB_USER", "notes"),
    password=os.getenv("DB_PASSWORD", "notes123"),
)


def conn():
    return psycopg2.connect(**DB)


def init_db(retries=30):
    for _ in range(retries):
        try:
            with conn() as c, c.cursor() as cur:
                cur.execute(
                    """CREATE TABLE IF NOT EXISTS notes (
                           id SERIAL PRIMARY KEY,
                           title TEXT NOT NULL,
                           body TEXT DEFAULT '',
                           created_at TIMESTAMP DEFAULT now())"""
                )
            return
        except psycopg2.OperationalError:
            time.sleep(1)
    raise RuntimeError("Database tidak bisa dihubungi")


init_db()


@app.get("/health")
def health():
    try:
        with conn() as c, c.cursor() as cur:
            cur.execute("SELECT 1")
        return jsonify(status="ok"), 200
    except Exception as e:
        return jsonify(status="error", detail=str(e)), 503


@app.get("/api/notes")
def list_notes():
    with conn() as c, c.cursor(cursor_factory=RealDictCursor) as cur:
        cur.execute("SELECT * FROM notes ORDER BY id DESC LIMIT 100")
        return jsonify(cur.fetchall())


@app.get("/api/notes/<int:nid>")
def get_note(nid):
    with conn() as c, c.cursor(cursor_factory=RealDictCursor) as cur:
        cur.execute("SELECT * FROM notes WHERE id=%s", (nid,))
        row = cur.fetchone()
    return (jsonify(row), 200) if row else (jsonify(error="not found"), 404)


@app.post("/api/notes")
def create_note():
    d = request.get_json(force=True, silent=True) or {}
    if not d.get("title"):
        return jsonify(error="title wajib diisi"), 400
    with conn() as c, c.cursor(cursor_factory=RealDictCursor) as cur:
        cur.execute(
            "INSERT INTO notes(title, body) VALUES (%s,%s) RETURNING *",
            (d["title"], d.get("body", "")),
        )
        return jsonify(cur.fetchone()), 201


@app.put("/api/notes/<int:nid>")
def update_note(nid):
    d = request.get_json(force=True, silent=True) or {}
    with conn() as c, c.cursor(cursor_factory=RealDictCursor) as cur:
        cur.execute(
            "UPDATE notes SET title=COALESCE(%s,title), body=COALESCE(%s,body) "
            "WHERE id=%s RETURNING *",
            (d.get("title"), d.get("body"), nid),
        )
        row = cur.fetchone()
    return (jsonify(row), 200) if row else (jsonify(error="not found"), 404)


@app.delete("/api/notes/<int:nid>")
def delete_note(nid):
    with conn() as c, c.cursor() as cur:
        cur.execute("DELETE FROM notes WHERE id=%s", (nid,))
        deleted = cur.rowcount
    return ("", 204) if deleted else (jsonify(error="not found"), 404)


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080)

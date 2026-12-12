// A stand-in for Cloudflare D1 in tests: SQLite from Node, with the
// worker/migrations applied in order. Only what the Worker uses.
import { DatabaseSync } from 'node:sqlite';
import { readFileSync, readdirSync } from 'node:fs';

type Value = string | number | null;

class Statement {
  constructor(private db: DatabaseSync, readonly sql: string, readonly args: Value[] = []) {}
  bind(...args: Value[]) {
    return new Statement(this.db, this.sql, args);
  }
  async first<T>(): Promise<T | null> {
    return (this.db.prepare(this.sql).get(...this.args) as T | undefined) ?? null;
  }
  async all<T>(): Promise<{ results: T[] }> {
    return { results: this.db.prepare(this.sql).all(...this.args) as T[] };
  }
  async run() {
    const r = this.db.prepare(this.sql).run(...this.args);
    return { meta: { changes: Number(r.changes) } };
  }
  runNow() {
    this.db.prepare(this.sql).run(...this.args);
  }
}

export function fakeD1() {
  const db = new DatabaseSync(':memory:');
  db.exec('PRAGMA foreign_keys = ON');
  const dir = new URL('../worker/migrations/', import.meta.url);
  for (const f of readdirSync(dir).filter((f) => f.endsWith('.sql')).sort()) db.exec(readFileSync(new URL(f, dir), 'utf8'));
  return {
    raw: db,
    prepare: (sql: string) => new Statement(db, sql),
    async batch(list: Statement[]) {
      db.exec('BEGIN');
      try {
        for (const s of list) s.runNow();
        db.exec('COMMIT');
      } catch (e) {
        db.exec('ROLLBACK');
        throw e;
      }
      return [];
    },
  };
}

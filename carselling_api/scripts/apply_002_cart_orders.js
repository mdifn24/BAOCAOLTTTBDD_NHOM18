const fs = require('fs');
const path = require('path');
const mysql = require('mysql2/promise');
require('dotenv').config({ path: path.join(__dirname, '..', '.env') });

(async () => {
  const sqlPath = path.join(__dirname, '..', 'sql', 'migrations', '002_cart_and_orders.sql');
  if (!fs.existsSync(sqlPath)) { console.error('Missing migration', sqlPath); process.exit(1); }
  const sql = fs.readFileSync(sqlPath, 'utf8');
  const dbConfig = {
    host: process.env.DB_HOST || 'localhost',
    user: process.env.DB_USER || 'root',
    password: process.env.DB_PASSWORD || '',
    database: process.env.DB_DATABASE || 'car_selling_backup',
    multipleStatements: true,
  };
  let conn;
  try {
    conn = await mysql.createConnection(dbConfig);
    console.log('Connected to DB. Running migration 002...');
    const [res] = await conn.query(sql);
    console.log('Migration 002 applied.');
    process.exit(0);
  } catch (err) {
    console.error('Failed to apply migration 002:', err);
    process.exit(2);
  } finally { if (conn) await conn.end(); }
})();
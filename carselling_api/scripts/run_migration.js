const fs = require('fs');
const path = require('path');
const mysql = require('mysql2/promise');
require('dotenv').config({ path: path.join(__dirname, '..', '.env') });

async function run() {
  const sqlPath = path.join(__dirname, '..', 'sql', 'migrations', '003_demote_accidental_admins.sql');
  if (!fs.existsSync(sqlPath)) {
    console.error('Migration file not found:', sqlPath);
    process.exit(1);
  }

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
    console.log('Connected to DB, running migration...');
    const [results] = await conn.query(sql);
    console.log('Primary migration executed successfully.');

    // Optional cleanup: remove admin entries from user_roles if table exists
    try {
      const cleanupSql = "DELETE ur FROM user_roles ur JOIN roles r ON r.id = ur.role_id WHERE r.name = 'admin'";
      const [c] = await conn.query(cleanupSql);
      console.log('Optional cleanup of user_roles executed.');
    } catch (e) {
      console.log('Optional cleanup skipped (user_roles may not exist).');
    }
    process.exit(0);
  } catch (err) {
    console.error('Migration failed:', err);
    process.exit(2);
  } finally {
    if (conn) await conn.end();
  }
}

run();

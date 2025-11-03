const mysql = require('mysql2/promise');
const bcrypt = require('bcryptjs');
const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '..', '.env') });

async function setPassword(password) {
  const dbConfig = {
    host: process.env.DB_HOST || 'localhost',
    user: process.env.DB_USER || 'root',
    password: process.env.DB_PASSWORD || '',
    database: process.env.DB_DATABASE || 'car_selling_backup',
  };

  let conn;
  try {
    conn = await mysql.createConnection(dbConfig);
    const salt = bcrypt.genSaltSync(10);
    const hash = bcrypt.hashSync(password, salt);
    const [res] = await conn.execute('UPDATE users SET password_hash = ? WHERE username = ?', [hash, 'admin']);
    console.log('Updated rows:', res.affectedRows);
    if (res.affectedRows === 0) {
      console.error('No user `admin` found.');
      process.exit(2);
    }
    console.log('Admin password updated successfully.');
    process.exit(0);
  } catch (err) {
    console.error('Failed to set admin password:', err);
    process.exit(1);
  } finally {
    if (conn) await conn.end();
  }
}

const pwd = process.argv[2] || process.env.ADMIN_PASSWORD;
if (!pwd) {
  console.error('Usage: node set_admin_password.js <new-password>  (or set ADMIN_PASSWORD env var)');
  process.exit(1);
}
setPassword(pwd);

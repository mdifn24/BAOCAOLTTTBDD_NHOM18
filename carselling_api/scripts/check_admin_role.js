const mysql = require('mysql2/promise');
const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '..', '.env') });

(async () => {
  const dbConfig = {
    host: process.env.DB_HOST || 'localhost',
    user: process.env.DB_USER || 'root',
    password: process.env.DB_PASSWORD || '',
    database: process.env.DB_DATABASE || 'car_selling_backup',
  };
  let conn;
  try {
    conn = await mysql.createConnection(dbConfig);
    const [users] = await conn.execute('SELECT id, role_id, username FROM users WHERE username = ?', ['admin']);
    console.log('admin row:', users);
    const [roles] = await conn.execute('SELECT id, name FROM roles');
    console.log('roles:', roles);
  } catch (e) {
    console.error(e);
  } finally { if (conn) await conn.end(); }
})();
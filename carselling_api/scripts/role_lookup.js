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
    const userId = 1; // admin
    console.log('Checking user row for admin...');
    const [urows] = await conn.execute('SELECT id, role_id, username FROM users WHERE id = ?', [userId]);
    console.log('user:', urows);

    console.log('Checking user_roles table existence...');
    const [tables] = await conn.execute("SHOW TABLES LIKE 'user_roles'");
    console.log('user_roles table exists:', tables.length > 0);

    console.log('Running login role query...');
    const [roleRows] = await conn.execute(`
      SELECT r.id, r.name, r.description
      FROM roles r
      LEFT JOIN user_roles ur ON ur.role_id = r.id
      WHERE ur.user_id = ? OR r.id = (SELECT role_id FROM users WHERE id = ?)
    `, [userId, userId]);
    console.log('roleRows:', roleRows);

    console.log('Direct lookup of roles by users.role_id...');
    const [r2] = await conn.execute('SELECT id, name FROM roles WHERE id = (SELECT role_id FROM users WHERE id = ?)', [userId]);
    console.log('roles by users.role_id:', r2);
  } catch (e) {
    console.error(e);
  } finally { if (conn) await conn.end(); }
})();
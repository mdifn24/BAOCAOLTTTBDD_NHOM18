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
    // find admin role id
    const [roles] = await conn.execute('SELECT id, name FROM roles WHERE name IN (?, ?)', ['admin', 'user']);
    const adminRole = roles.find(r => r.name === 'admin');
    if (!adminRole) {
      console.error('No admin role found');
      process.exit(2);
    }
    const adminRoleId = adminRole.id;
    // update users.role_id for admin username
    const [res] = await conn.execute('UPDATE users SET role_id = ? WHERE username = ?', [adminRoleId, 'admin']);
    console.log('Updated rows:', res.affectedRows);
    // ensure entry in user_roles
    try {
      await conn.execute('INSERT IGNORE INTO user_roles (user_id, role_id) SELECT id, ? FROM users WHERE username = ?', [adminRoleId, 'admin']);
    } catch (e) {
      // if user_roles missing, ignore
      console.log('Could not insert into user_roles (table may not exist) - ignored');
    }
    console.log('Admin role assignment applied.');
    process.exit(0);
  } catch (e) {
    console.error(e);
    process.exit(1);
  } finally { if (conn) await conn.end(); }
})();
// Import các thư viện cần thiết
const express = require('express');
const mysql = require('mysql2/promise');
const cors = require('cors');
const multer = require('multer');
const path = require('path');
const fs = require('fs');
require('dotenv').config();

// Khởi tạo ứng dụng Express
const app = express();
app.use(cors());
app.use(express.json()); // Thêm middleware để xử lý JSON
// Simple request logger for debugging
app.use((req, res, next) => {
    console.log(`[REQ] ${req.method} ${req.url} - headers:`, Object.keys(req.headers));
    next();
});
// JWT and auth middleware - placed early so it runs before route handlers
// (moved earlier in file)

// Simple auth middleware to decode JWT and set req.user
async function authMiddleware(req, res, next) {
    const auth = req.headers['authorization'];
    if (!auth) return next();
    const parts = auth.split(' ');
    if (parts.length !== 2 || parts[0] !== 'Bearer') return next();
    const token = parts[1];
    try {
        const payload = jwt.verify(token, JWT_SECRET);
        req.user = payload; // payload should contain user id and username
        // If possible, check whether this user has been blocked in the DB and refuse requests early.
        try {
            // dbConfig and mysql are defined later in the file but will be present at runtime
            if (req.user && req.user.id && typeof mysql !== 'undefined' && typeof dbConfig !== 'undefined') {
                const conn = await mysql.createConnection(dbConfig);
                try {
                    const [urows] = await conn.execute('SELECT is_blocked FROM users WHERE id = ?', [req.user.id]);
                    if (Array.isArray(urows) && urows.length > 0) {
                        const blocked = urows[0].is_blocked;
                        if (blocked === 1 || blocked === '1') {
                            // Immediately respond with 403 Forbidden for blocked accounts
                            await conn.end();
                            return res.status(403).json({ message: 'Tài khoản đã bị khóa' });
                        }
                    }
                } catch (e) {
                    // ignore DB errors here - do not block requests if check fails
                    console.warn('Auth middleware: could not verify is_blocked status:', e && e.message ? e.message : e);
                } finally {
                    try { if (conn) await conn.end(); } catch(_) {}
                }
            }
        } catch (inner) {
            // ignore
        }
    } catch (err) {
        // invalid token: log the error and attach to request for diagnostics
        console.error('JWT verify failed:', err && err.message ? err.message : err);
        req.tokenError = err && err.message ? err.message : String(err);
        // Also log a short preview of the token and decoded payload for diagnostics
        try {
            const preview = (typeof token === 'string' && token.length > 30) ? token.substring(0, 30) + '...' : token;
            console.warn('Token preview for failed verify:', preview);
            const decoded = jwt.decode(token);
            console.warn('jwt.decode result (unverified):', decoded);
        } catch (dErr) {
            console.error('Error decoding token for diagnostics:', dErr && dErr.message ? dErr.message : dErr);
        }
        // Development fallback: when enabled, attempt to decode token payload without verification
        // This is ONLY for local testing and must NOT be enabled in production.
        try {
            const allowDev = process.env.NODE_ENV === 'development' || process.env.DEV_TRUST_TOKEN_PAYLOAD === '1';
            if (allowDev) {
                const decoded = jwt.decode(token);
                console.warn('DEV-FALLBACK: jwt.verify failed but DEV_TRUST_TOKEN_PAYLOAD enabled - using unverified payload for req.user', decoded);
                if (decoded) req.user = decoded;
            }
        } catch (inner) {
            // ignore decode errors - we'll remain unauthenticated
            console.error('DEV-FALLBACK decode failed:', inner && inner.message ? inner.message : inner);
        }
    }
    next();
}

app.use(authMiddleware);
// Allow user to delete their own order, or admin to delete any order
app.delete('/api/orders/:id', async (req, res) => {
    const id = req.params.id;
    let connection;
    try {
        // debug log incoming auth and user
        console.log('DEBUG DELETE /api/orders/:id - Authorization header:', req.headers['authorization']);
        console.log('DEBUG DELETE /api/orders/:id - req.user:', req.user);
        // If an Authorization header was provided but token verification failed, return explicit 401 with reason
        const authHeader = req.headers['authorization'];
        if (authHeader && (!req.user || !req.user.id)) {
            // dev bypass allowed when explicit env set
            if (process.env.NODE_ENV === 'development' || process.env.DEV_ALLOW_UNAUTH_DELETE === '1') {
                console.log('WARNING: Dev-mode unauthenticated order delete allowed');
                connection = await mysql.createConnection(dbConfig);
                const [r2] = await connection.execute('DELETE FROM orders WHERE id = ?', [id]);
                return res.status(200).json({ message: 'Deleted (dev unauth)', deleted: r2.affectedRows || 0 });
            }
            return res.status(401).json({ message: 'Invalid token or session', error: req.tokenError || 'token invalid' });
        }
        // require authentication for operations below
        if (!req.user || !req.user.id) return res.status(401).json({ message: 'Unauthorized' });
        const requesterId = req.user.id;
        const isAdmin = Array.isArray(req.user.roles) && req.user.roles.includes('admin');

        connection = await mysql.createConnection(dbConfig);

        // ensure orders table exists
        const [tbl] = await connection.execute("SHOW TABLES LIKE 'orders'");
        if (!Array.isArray(tbl) || tbl.length === 0) {
            return res.status(404).json({ message: 'orders table not found' });
        }

        // If not admin, verify ownership
        if (!isAdmin) {
            const [rows] = await connection.execute('SELECT user_id, car_id FROM orders WHERE id = ?', [id]);
            if (rows.length === 0) return res.status(404).json({ message: 'Order not found' });
            const order = rows[0];
            if (order.user_id !== requesterId) return res.status(403).json({ message: 'Forbidden' });

            // Delete the order
            const [r] = await connection.execute('DELETE FROM orders WHERE id = ? AND user_id = ?', [id, requesterId]);

            // Try to reset car status to available if it was pending_approval
            try {
                if (order.car_id) {
                    await connection.execute("UPDATE cars SET status = 'available' WHERE id = ? AND status = 'pending_approval'", [order.car_id]);
                }
            } catch (e) {
                console.log('Ignored error when updating car status after order delete:', e && e.message ? e.message : e);
            }

            return res.status(200).json({ message: 'Deleted', deleted: r.affectedRows || 0 });
        }

        // Admin path: delete any order by id
        const [r2] = await connection.execute('DELETE FROM orders WHERE id = ?', [id]);
        res.status(200).json({ message: 'Deleted', deleted: r2.affectedRows || 0 });
    } catch (error) {
        console.error('Error deleting order:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally {
        if (connection) await connection.end();
    }
        // If no authenticated user, allow in development mode for local testing only
        if (!req.user || !req.user.id) {
            if (process.env.NODE_ENV === 'development' || process.env.DEV_ALLOW_UNAUTH_DELETE === '1') {
                console.log('WARNING: Dev-mode unauthenticated order delete allowed');
                // proceed as admin deletion path below
                connection = await mysql.createConnection(dbConfig);
                const [r2] = await connection.execute('DELETE FROM orders WHERE id = ?', [id]);
                return res.status(200).json({ message: 'Deleted (dev unauth)', deleted: r2.affectedRows || 0 });
            }
            return res.status(401).json({ message: 'Unauthorized' });
        }
});

// DELETE all orders for current user; admin can pass ?userId= to delete for any user
app.delete('/api/orders', async (req, res) => {
    let connection;
    try {
        // debug incoming auth for diagnostics
        console.log('DEBUG DELETE /api/orders - Authorization header:', req.headers['authorization']);
        console.log('DEBUG DELETE /api/orders - req.user:', req.user);

        // must be authenticated or admin-specified in dev
        const isAdmin = req.user && Array.isArray(req.user.roles) && req.user.roles.includes('admin');
        const targetUserId = req.query.userId ? parseInt(req.query.userId, 10) : (req.user ? req.user.id : null);

        // If Authorization header present but token invalid, return explicit 401 with reason
        const authHeader = req.headers['authorization'];
        if (authHeader && (!req.user || !req.user.id)) {
            if (process.env.NODE_ENV === 'development' || process.env.DEV_ALLOW_UNAUTH_DELETE === '1') {
                console.log('WARNING: Dev-mode unauthenticated bulk order delete allowed');
                // simulate deletion when DB not available or token invalid in dev
            } else {
                return res.status(401).json({ message: 'Invalid token or session', error: req.tokenError || 'token invalid' });
            }
        }

        if (!targetUserId) {
            return res.status(401).json({ message: 'Unauthorized' });
        }

        if (req.user == null && !isAdmin) {
            // allow dev bypass if env set (handled above), otherwise reject
            return res.status(401).json({ message: 'Unauthorized' });
        }

        connection = await mysql.createConnection(dbConfig);
        await connection.beginTransaction();

        // collect car_ids from orders to potentially reset car status
        const [rows] = await connection.execute('SELECT id, car_id FROM orders WHERE user_id = ?', [targetUserId]);
        const orderIds = rows.map(r => r.id);
        const carIds = rows.map(r => r.car_id).filter(id => id != null);

        let deleted = 0;
        if (orderIds.length > 0) {
            const placeholders = orderIds.map(() => '?').join(',');
            const [r] = await connection.execute(`DELETE FROM orders WHERE id IN (${placeholders})`, orderIds);
            deleted = r.affectedRows || 0;
        }

        // reset car status to available where appropriate
        if (carIds.length > 0) {
            const placeholders2 = carIds.map(() => '?').join(',');
            try {
                await connection.execute(`UPDATE cars SET status = 'available' WHERE id IN (${placeholders2}) AND status = 'pending_approval'`, carIds);
            } catch (e) {
                console.log('Ignored error resetting car status after bulk delete:', e && e.message ? e.message : e);
            }
        }

        await connection.commit();
        res.status(200).json({ message: 'Deleted orders', deleted });
    } catch (error) {
        if (connection) await connection.rollback();
        console.error('Error deleting all orders:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally {
        if (connection) await connection.end();
    }
});

// Global error handlers to surface crashes
process.on('uncaughtException', (err) => {
    console.error('UNCAUGHT EXCEPTION:', err && err.stack ? err.stack : err);
});
process.on('unhandledRejection', (reason, p) => {
    console.error('UNHANDLED REJECTION at:', p, 'reason:', reason);
});
process.on('exit', (code) => {
    console.log('Process exiting with code', code);
});
process.on('SIGINT', () => {
    console.log('Received SIGINT, exiting');
    process.exit(0);
});
process.on('beforeExit', (code) => {
    console.log('Process beforeExit with code', code, '- keeping alive for debug');
});
// Thư mục lưu file upload
const UPLOAD_DIR = path.join(__dirname, 'uploads');
if (!fs.existsSync(UPLOAD_DIR)) fs.mkdirSync(UPLOAD_DIR, { recursive: true });

// Cấu hình multer
const storage = multer.diskStorage({
    destination: (req, file, cb) => cb(null, UPLOAD_DIR),
    filename: (req, file, cb) => {
        const ext = path.extname(file.originalname);
        const base = path.basename(file.originalname, ext).replace(/[^a-z0-9]/gi, '_').toLowerCase();
        cb(null, `${Date.now()}_${base}${ext}`);
    }
});
const upload = multer({ storage });

// Serve static uploaded files
app.use('/uploads', express.static(UPLOAD_DIR));
const port = process.env.PORT || 3000;

// Cấu hình kết nối đến CSDL MySQL
const dbConfig = {
    host: process.env.DB_HOST,
    user: process.env.DB_USER,
    password: process.env.DB_PASSWORD,
    database: process.env.DB_DATABASE,
};

const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const JWT_SECRET = process.env.JWT_SECRET || 'replace_this_in_prod';

// Simple auth middleware to decode JWT and set req.user
async function authMiddleware(req, res, next) {
    const auth = req.headers['authorization'];
    if (!auth) return next();
    const parts = auth.split(' ');
    if (parts.length !== 2 || parts[0] !== 'Bearer') return next();
    const token = parts[1];
    try {
        const payload = jwt.verify(token, JWT_SECRET);
        req.user = payload; // payload should contain user id and username
        // If possible, check whether this user has been blocked in the DB and refuse requests early.
        try {
            if (req.user && req.user.id && typeof mysql !== 'undefined' && typeof dbConfig !== 'undefined') {
                const conn = await mysql.createConnection(dbConfig);
                try {
                    const [urows] = await conn.execute('SELECT is_blocked FROM users WHERE id = ?', [req.user.id]);
                    if (Array.isArray(urows) && urows.length > 0) {
                        const blocked = urows[0].is_blocked;
                        if (blocked === 1 || blocked === '1') {
                            await conn.end();
                            return res.status(403).json({ message: 'Tài khoản đã bị khóa' });
                        }
                    }
                } catch (e) {
                    console.warn('Auth middleware: could not verify is_blocked status:', e && e.message ? e.message : e);
                } finally {
                    try { if (conn) await conn.end(); } catch(_) {}
                }
            }
        } catch (inner) {
            // ignore
        }
    } catch (err) {
        // invalid token: log the error and attach to request for diagnostics
        console.error('JWT verify failed:', err && err.message ? err.message : err);
        req.tokenError = err && err.message ? err.message : String(err);
        // Also log a short preview of the token and decoded payload for diagnostics
        try {
            const preview = (typeof token === 'string' && token.length > 30) ? token.substring(0, 30) + '...' : token;
            console.warn('Token preview for failed verify:', preview);
            const decoded = jwt.decode(token);
            console.warn('jwt.decode result (unverified):', decoded);
        } catch (dErr) {
            console.error('Error decoding token for diagnostics:', dErr && dErr.message ? dErr.message : dErr);
        }
        // Development fallback: when enabled, attempt to decode token payload without verification
        // This is ONLY for local testing and must NOT be enabled in production.
        try {
            const allowDev = process.env.NODE_ENV === 'development' || process.env.DEV_TRUST_TOKEN_PAYLOAD === '1';
            if (allowDev) {
                const decoded = jwt.decode(token);
                console.warn('DEV-FALLBACK: jwt.verify failed but DEV_TRUST_TOKEN_PAYLOAD enabled - using unverified payload for req.user', decoded);
                if (decoded) req.user = decoded;
            }
        } catch (inner) {
            // ignore decode errors - we'll remain unauthenticated
            console.error('DEV-FALLBACK decode failed:', inner && inner.message ? inner.message : inner);
        }
    }
    next();
}

app.use(authMiddleware);

// Cache of showroom columns to avoid repeatedly querying schema
let _showroomColumnsCache = null;
async function getShowroomColumns(connection) {
    if (_showroomColumnsCache) return _showroomColumnsCache;
    try {
        const [cols] = await connection.execute("SHOW COLUMNS FROM showrooms");
        _showroomColumnsCache = cols.map(c => c.Field);
    } catch (e) {
        // If table doesn't exist or error, return empty array to avoid crashes
        _showroomColumnsCache = [];
    }
    return _showroomColumnsCache;
}

// Ensure a 'sales' archive table exists so deleted orders can be preserved for revenue reports
async function ensureSalesTableExists(connection) {
    try {
        // Create a minimal sales table to archive order records for reporting.
        // order_id is kept to avoid double-archiving same order.
        const ddl = `
            CREATE TABLE IF NOT EXISTS sales (
                id INT PRIMARY KEY AUTO_INCREMENT,
                order_id INT NULL,
                car_id INT NULL,
                buyer_id INT NULL,
                amount DECIMAL(20,2) DEFAULT 0,
                sold_at DATETIME NULL,
                car_title VARCHAR(255) NULL,
                archived_at DATETIME DEFAULT CURRENT_TIMESTAMP,
                UNIQUE KEY uq_order_id (order_id)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
        `;
        await connection.execute(ddl);
    } catch (e) {
        console.error('ensureSalesTableExists error:', e && e.message ? e.message : e);
        // Do not throw - archiving is best-effort.
    }
}

// Load modular API route files (if present)
try {
    const cartOrders = require('./api/cart_orders');
    if (typeof cartOrders === 'function') {
        try {
            cartOrders(app, mysql, dbConfig);
            console.log('Loaded api/cart_orders routes');
        } catch (err) {
            console.error('Failed to initialize api/cart_orders:', err);
        }
    }
} catch (e) {
    console.error('Failed to require api/cart_orders:', e);
}
// Load admin support routes (tickets, replies) if present
try {
    const adminSupport = require('./api/admin_support');
    if (typeof adminSupport === 'function') {
        try {
            adminSupport(app, mysql, dbConfig);
            console.log('Loaded api/admin_support routes');
        } catch (err) {
            console.error('Failed to initialize api/admin_support:', err);
        }
    }
} catch (e) {
    // not fatal — continue without admin support module
    console.log('api/admin_support module not present or failed to load (continuing):', e && e.message ? e.message : e);
}

// Endpoint để lấy tất cả xe (hỗ trợ tìm kiếm theo make hoặc keyword)
app.get('/api/cars', async (req, res) => {
    let connection;
    try {
        const { make, keyword } = req.query; // Lấy make hoặc keyword từ URL (ví dụ: /api/cars?make=toyota)
        console.log(`Đã nhận được yêu cầu đến /api/cars với make: ${make || 'không có'}, keyword: ${keyword || 'không có'}`);

        connection = await mysql.createConnection(dbConfig);
        
        // Bắt đầu với câu truy vấn cơ bản
        let sqlQuery = `
            SELECT 
                c.id, c.title, c.price, c.year, c.mileage,
                mk.name AS make, md.name AS model,
                (SELECT image_url FROM car_images WHERE car_id = c.id AND is_thumbnail = TRUE LIMIT 1) AS thumbnail_url
            FROM cars c
            JOIN makes mk ON c.make_id = mk.id
            JOIN models md ON c.model_id = md.id
        `;

        const params = []; // Mảng chứa các giá trị cho truy vấn, để chống SQL Injection
        const whereClauses = ["(c.status = 'available' OR c.status = 'pending_approval')"];

        // Nếu có make, thêm điều kiện WHERE để lọc theo hãng (partial match)
        if (make && make.trim() !== '') {
            whereClauses.push(`mk.name LIKE ?`);
            params.push(`%${make}%`);
        }

        // Nếu có keyword, thêm điều kiện WHERE bổ sung (tìm theo title/make/model)
        if (keyword && keyword.trim() !== '') {
            whereClauses.push(`(c.title LIKE ? OR mk.name LIKE ? OR md.name LIKE ?)`);
            const searchTerm = `%${keyword}%`;
            params.push(searchTerm, searchTerm, searchTerm);
        }

        // Ghép các điều kiện WHERE lại
        sqlQuery += ` WHERE ${whereClauses.join(' AND ')}`;
        sqlQuery += ` ORDER BY c.created_at DESC;`;
        
        console.log("Đang thực thi truy vấn:", sqlQuery, params);
        
        const [rows] = await connection.execute(sqlQuery, params);
        console.log("Truy vấn CSDL thành công, đã trả về dữ liệu.");
        res.status(200).json(rows);

    } catch (error) {
        console.error('Lỗi khi truy vấn danh sách xe:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally {
        if (connection) {
            await connection.end();
        }
    }
});

// Auth endpoints: register & login
app.post('/api/auth/register', async (req, res) => {
    let connection;
    try {
        const { username, password, email, full_name } = req.body;
        if (!username || !password) return res.status(400).json({ message: 'username and password required' });

        connection = await mysql.createConnection(dbConfig);
        // check existing
        const [exists] = await connection.execute('SELECT id FROM users WHERE username = ?', [username]);
        if (exists.length > 0) return res.status(409).json({ message: 'username exists' });

        const salt = bcrypt.genSaltSync(10);
        const hash = bcrypt.hashSync(password, salt);

        // find 'user' role id, create if missing
        const [roleRows] = await connection.execute('SELECT id FROM roles WHERE name = ?', ['user']);
        let userRoleId;
        if (roleRows.length === 0) {
            const [r] = await connection.execute('INSERT INTO roles (name) VALUES (?)', ['user']);
            userRoleId = r.insertId;
        } else {
            userRoleId = roleRows[0].id;
        }

        // insert into users with role_id set to user role
        const [result] = await connection.execute('INSERT INTO users (role_id, username, password_hash, email, full_name) VALUES (?, ?, ?, ?, ?)', [userRoleId, username, hash, email || null, full_name || null]);
        const userId = result.insertId;

        // also insert into user_roles if table exists (defensive)
        try {
            await connection.execute('INSERT IGNORE INTO user_roles (user_id, role_id) VALUES (?, ?)', [userId, userRoleId]);
        } catch (e) {
            // ignore if table missing
        }

        const token = jwt.sign({ id: userId, username, roles: ['user'] }, JWT_SECRET, { expiresIn: '30d' });
        res.status(201).json({ user: { id: userId, username, email, full_name }, token });
    } catch (error) {
        console.error('Lỗi khi đăng ký:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally { if (connection) await connection.end(); }
});

app.post('/api/auth/login', async (req, res) => {
    let connection;
    try {
        const { username, password } = req.body;
        if (!username || !password) return res.status(400).json({ message: 'username and password required' });

        connection = await mysql.createConnection(dbConfig);
    const [rows] = await connection.execute('SELECT id, role_id, username, password_hash, email, full_name, is_blocked FROM users WHERE username = ?', [username]);
        if (rows.length === 0) return res.status(401).json({ message: 'Invalid credentials' });

        const user = rows[0];
        const ok = bcrypt.compareSync(password, user.password_hash);
        if (!ok) return res.status(401).json({ message: 'Invalid credentials' });
        // If the users table contains an is_blocked flag and this account is blocked, reject login
        if (typeof user.is_blocked !== 'undefined' && (user.is_blocked === 1 || user.is_blocked === '1')) {
            return res.status(403).json({ message: 'Tài khoản của bạn đã bị khóa. Vui lòng liên hệ quản trị.' });
        }
        // fetch roles for user: robustly check user_roles table first; fallback to users.role_id
        let roles = [];
        try {
            // check if user_roles exists
            const [tables] = await connection.execute("SHOW TABLES LIKE 'user_roles'");
            if (tables.length > 0) {
                const [roleRows] = await connection.execute(`
                    SELECT r.id, r.name, r.description
                    FROM roles r
                    JOIN user_roles ur ON ur.role_id = r.id
                    WHERE ur.user_id = ?
                `, [user.id]);
                roles = roleRows.map(r => ({ id: r.id, name: r.name, description: r.description }));
            }
            // fallback: if no roles found via user_roles, try users.role_id
            if (roles.length === 0 && user.role_id) {
                try {
                    const [rrows] = await connection.execute('SELECT id, name, description FROM roles WHERE id = ?', [user.role_id]);
                    roles = rrows.map(r => ({ id: r.id, name: r.name, description: r.description }));
                } catch (e) {
                    // ignore
                }
            }
            // final fallback: if still empty, but this is the seeded admin username, assume admin role
            if (roles.length === 0 && user.username && user.username.toLowerCase() === 'admin') {
                roles = [{ id: user.role_id || null, name: 'admin', description: 'Administrator (fallback)' }];
            }
        } catch (e) {
            // unexpected error; keep roles empty
            console.error('Error while fetching roles for user:', e);
        }

    console.log('Login - user.role_id =', user.role_id, 'fetched roles =', roles);
        let roleNames = roles.map(r => r.name);
        // Hotfix fallback: if no roles found but username is admin, ensure token contains admin role
        if (roleNames.length === 0 && user.username && user.username.toLowerCase() === 'admin') {
            roleNames = ['admin'];
            // also populate roles array for response
            if (roles.length === 0) roles = [{ id: user.role_id || null, name: 'admin', description: 'Administrator (forced)' }];
        }
    // Account block check enforced above: blocked accounts cannot log in

        const token = jwt.sign({ id: user.id, username: user.username, roles: roleNames }, JWT_SECRET, { expiresIn: '30d' });
        res.status(200).json({ user: { id: user.id, username: user.username, email: user.email, full_name: user.full_name, roles }, token });
    } catch (error) {
        console.error('Lỗi khi login:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally { if (connection) await connection.end(); }
});

// Endpoint chi tiết xe
app.get('/api/cars/:id', async (req, res) => {
    let connection;
    try {
        const carId = req.params.id;
        console.log(`Đã nhận được yêu cầu chi tiết xe với ID: ${carId}`);

        connection = await mysql.createConnection(dbConfig);
        
        const carQuery = `
            SELECT c.id, c.title, c.description, c.price, c.year, c.mileage,
                   mk.name AS make, md.name AS model,
                   s.name AS showroom_name, s.address AS showroom_address, s.phone AS showroom_phone
            FROM cars c
            JOIN makes mk ON c.make_id = mk.id
            JOIN models md ON c.model_id = md.id
            JOIN showrooms s ON c.showroom_id = s.id
            WHERE c.id = ?;
        `;

        const [rows] = await connection.execute(carQuery, [carId]);
        if (rows.length === 0) {
            console.log(`Không tìm thấy xe với ID: ${carId}`);
            return res.status(404).json({ message: 'Không tìm thấy xe' });
        }

        const carDetail = rows[0];

        // Lấy danh sách ảnh (id, image_url, is_thumbnail)
        const [images] = await connection.execute('SELECT id, image_url, is_thumbnail FROM car_images WHERE car_id = ? ORDER BY id ASC', [carId]);
        carDetail.images = images; // array of objects

        console.log("Đã tìm thấy thông tin chi tiết xe:", carDetail);
        res.status(200).json(carDetail);
    } catch (error) {
        console.error('Lỗi khi truy vấn chi tiết xe:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally {
        if (connection) {
            await connection.end();
        }
    }
});

// POST endpoint để tạo xe mới
// POST with optional files: fields 'thumbnail' (single) and 'images' (multiple)

// Endpoint để xóa ảnh (xoá file và bản ghi DB)
app.delete('/api/car_images/:id', async (req, res) => {
    let connection;
    try {
        const imgId = req.params.id;
        connection = await mysql.createConnection(dbConfig);

        const [rows] = await connection.execute('SELECT image_url FROM car_images WHERE id = ?', [imgId]);
        if (rows.length === 0) {
            return res.status(404).json({ message: 'Không tìm thấy ảnh' });
        }

        const imageUrl = rows[0].image_url; // format: /uploads/filename
        const filename = imageUrl.replace(/^\/uploads\//, '').replace(/^\/+/, '');
        const filePath = path.join(UPLOAD_DIR, filename);

        // Xoá file nếu tồn tại
        if (fs.existsSync(filePath)) {
            fs.unlinkSync(filePath);
        }

        // Xoá bản ghi DB
        await connection.execute('DELETE FROM car_images WHERE id = ?', [imgId]);

        res.status(200).json({ message: 'Xóa ảnh thành công' });
    } catch (error) {
        console.error('Lỗi khi xóa ảnh:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally {
        if (connection) await connection.end();
    }
});
app.post('/api/cars', upload.fields([{ name: 'thumbnail', maxCount: 1 }, { name: 'images', maxCount: 10 }]), async (req, res) => {
    let connection;
    try {
        // When multipart, text fields are in req.body
        const { title, price, year, mileage, make, model, showroom_id, description } = req.body;
        
        connection = await mysql.createConnection(dbConfig);
        
        // Lấy make_id và model_id
        const [makeResult] = await connection.execute('SELECT id FROM makes WHERE name = ?', [make]);
        const [modelResult] = await connection.execute('SELECT id FROM models WHERE name = ?', [model]);
        
        if (makeResult.length === 0 || modelResult.length === 0) {
            return res.status(400).json({ message: 'Hãng xe hoặc model không hợp lệ' });
        }
        
        const make_id = makeResult[0].id;
        const model_id = modelResult[0].id;
        
        const sqlQuery = `
            INSERT INTO cars (title, price, year, mileage, make_id, model_id, showroom_id, description, status)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'available')
        `;
        
        const [result] = await connection.execute(sqlQuery, [
            title, price, year, mileage, make_id, model_id, showroom_id, description
        ]);

        // Lưu ảnh (nếu có) vào bảng car_images
        const carId = result.insertId;
        if (req.files) {
            const thumbnailFiles = req.files['thumbnail'] || [];
            const imageFiles = req.files['images'] || [];

            for (const f of thumbnailFiles) {
                const url = `/uploads/${f.filename}`;
                await connection.execute('INSERT INTO car_images (car_id, image_url, is_thumbnail) VALUES (?, ?, TRUE)', [carId, url]);
            }
            for (const f of imageFiles) {
                const url = `/uploads/${f.filename}`;
                await connection.execute('INSERT INTO car_images (car_id, image_url, is_thumbnail) VALUES (?, ?, FALSE)', [carId, url]);
            }
        }
        
        const [newCar] = await connection.execute(`
            SELECT c.*, mk.name as make, md.name as model,
                   (SELECT image_url FROM car_images WHERE car_id = c.id AND is_thumbnail = TRUE LIMIT 1) AS thumbnail_url
            FROM cars c 
            JOIN makes mk ON c.make_id = mk.id 
            JOIN models md ON c.model_id = md.id 
            WHERE c.id = ?`,
            [result.insertId]
        );
        
        res.status(201).json(newCar[0]);
    } catch (error) {
        console.error('Lỗi khi tạo xe mới:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally {
        if (connection) await connection.end();
    }
});

// PUT endpoint để cập nhật xe
// PUT with optional files
app.put('/api/cars/:id', upload.fields([{ name: 'thumbnail', maxCount: 1 }, { name: 'images', maxCount: 10 }]), async (req, res) => {
    let connection;
    try {
        const carId = req.params.id;
        const { title, price, year, mileage, make, model, showroom_id, description } = req.body;
        
        connection = await mysql.createConnection(dbConfig);
        
        // Lấy make_id và model_id
        const [makeResult] = await connection.execute('SELECT id FROM makes WHERE name = ?', [make]);
        const [modelResult] = await connection.execute('SELECT id FROM models WHERE name = ?', [model]);
        
        if (makeResult.length === 0 || modelResult.length === 0) {
            return res.status(400).json({ message: 'Hãng xe hoặc model không hợp lệ' });
        }
        
        const make_id = makeResult[0].id;
        const model_id = modelResult[0].id;
        
        const sqlQuery = `
            UPDATE cars 
            SET title = ?, price = ?, year = ?, mileage = ?, 
                make_id = ?, model_id = ?, showroom_id = ?, description = ?
            WHERE id = ?
        `;
        
        await connection.execute(sqlQuery, [
            title, price, year, mileage, make_id, model_id, showroom_id, description, carId
        ]);

        // Lưu ảnh nếu có; ta sẽ thêm các ảnh mới vào car_images
        if (req.files) {
            const thumbnailFiles = req.files['thumbnail'] || [];
            const imageFiles = req.files['images'] || [];

            for (const f of thumbnailFiles) {
                const url = `/uploads/${f.filename}`;
                // Đánh dấu các thumbnail hiện tại là FALSE (nếu cần) và chèn mới
                await connection.execute('UPDATE car_images SET is_thumbnail = FALSE WHERE car_id = ?', [carId]);
                await connection.execute('INSERT INTO car_images (car_id, image_url, is_thumbnail) VALUES (?, ?, TRUE)', [carId, url]);
            }
            for (const f of imageFiles) {
                const url = `/uploads/${f.filename}`;
                await connection.execute('INSERT INTO car_images (car_id, image_url, is_thumbnail) VALUES (?, ?, FALSE)', [carId, url]);
            }
        }
        
        const [updatedCar] = await connection.execute(
            'SELECT c.*, mk.name as make, md.name as model FROM cars c JOIN makes mk ON c.make_id = mk.id JOIN models md ON c.model_id = md.id WHERE c.id = ?',
            [carId]
        );
        
        if (updatedCar.length === 0) {
            return res.status(404).json({ message: 'Không tìm thấy xe' });
        }
        
        res.status(200).json(updatedCar[0]);
    } catch (error) {
        console.error('Lỗi khi cập nhật xe:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally {
        if (connection) await connection.end();
    }
});

// DELETE endpoint để xóa xe
app.delete('/api/cars/:id', async (req, res) => {
    let connection;
    try {
        const carId = req.params.id;
        
        connection = await mysql.createConnection(dbConfig);
        
        // Xóa mềm bằng cách cập nhật trạng thái
        const sqlQuery = `UPDATE cars SET status = 'deleted' WHERE id = ?`;
        const [result] = await connection.execute(sqlQuery, [carId]);
        
        if (result.affectedRows === 0) {
            return res.status(404).json({ message: 'Không tìm thấy xe' });
        }
        
        res.status(200).json({ message: 'Xóa xe thành công' });
    } catch (error) {
        console.error('Lỗi khi xóa xe:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally {
        if (connection) await connection.end();
    }
});

// NOTE: server will be started at the end of this file after all routes are registered

// ----------------- Admin endpoints -----------------
// Lấy danh sách roles
app.get('/api/admin/roles', async (req, res) => {
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        // kiểm tra bảng roles tồn tại
        const [tbl] = await connection.execute("SHOW TABLES LIKE 'roles'");
        if (!Array.isArray(tbl) || tbl.length === 0) {
            console.log('DEBUG: roles table missing');
            return res.status(200).json([]);
        }
        const [rows] = await connection.execute('SELECT id, name, description FROM roles ORDER BY id');
        res.status(200).json(rows);
    } catch (error) {
        console.error('Lỗi khi lấy roles:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally {
        if (connection) await connection.end();
    }
});

// Diagnostic endpoint: trả trạng thái DB và list tables
app.get('/api/admin/diag', async (req, res) => {
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        const [tables] = await connection.execute("SHOW TABLES");

        // Additional diagnostics: counts for sales and orders and sample rows
        const diag = { tables };

        try {
            const [salesTbl] = await connection.execute("SHOW TABLES LIKE 'sales'");
            const hasSales = Array.isArray(salesTbl) && salesTbl.length > 0;
            diag.salesTableExists = hasSales;
            if (hasSales) {
                const [cnt] = await connection.execute('SELECT COUNT(*) AS cnt FROM sales');
                diag.salesCount = cnt[0].cnt || 0;
                const [sample] = await connection.execute('SELECT id, car_id, buyer_id, amount, sold_at FROM sales ORDER BY sold_at DESC LIMIT 5');
                diag.salesSample = sample;
            }
        } catch (e) {
            diag.salesError = e && e.message ? e.message : String(e);
        }

        try {
            const [ordersTbl] = await connection.execute("SHOW TABLES LIKE 'orders'");
            const hasOrders = Array.isArray(ordersTbl) && ordersTbl.length > 0;
            diag.ordersTableExists = hasOrders;
            if (hasOrders) {
                const [cnt2] = await connection.execute("SELECT COUNT(*) AS cnt FROM orders");
                diag.ordersCount = cnt2[0].cnt || 0;
                // count of completed/confirmed orders used by revenue aggregation
                const [cnt3] = await connection.execute("SELECT COUNT(*) AS cnt FROM orders WHERE status IN ('confirmed','completed')");
                diag.ordersCompletedCount = cnt3[0].cnt || 0;
                const [sample2] = await connection.execute("SELECT id, user_id, car_id, amount, status, created_at FROM orders ORDER BY created_at DESC LIMIT 5");
                diag.ordersSample = sample2;
            }
        } catch (e) {
            diag.ordersError = e && e.message ? e.message : String(e);
        }

        return res.json({ ok: true, diag });
    } catch (e) {
        console.error('Diag error:', e);
        return res.status(500).json({ ok: false, error: e.message || String(e) });
    } finally { if (connection) await connection.end(); }
});

// Mock users for debugging (does not touch DB)
app.get('/api/admin/mock/users', (req, res) => {
    const users = [
        { id: 1, username: 'admin', email: 'admin@example.com', is_blocked: 0, roles: [{ id: 1, name: 'admin' }] },
        { id: 2, username: 'user1', email: 'user1@example.com', is_blocked: 0, roles: [{ id: 2, name: 'user' }] },
    ];
    res.json(users);
});

// Mock sales for a user (helpful for frontend testing when real sales table is missing)
app.get('/api/admin/mock/users/:id/sales', (req, res) => {
    const userId = parseInt(req.params.id, 10) || 0;
    const samples = {
        1: [
            { id: 101, car_id: 10, buyer_id: 1, amount: 150000000, sold_at: new Date().toISOString(), car_title: 'Toyota Corolla 2020' },
            { id: 102, car_id: 12, buyer_id: 1, amount: 220000000, sold_at: new Date().toISOString(), car_title: 'Honda Civic 2019' },
        ],
        2: [
            { id: 201, car_id: 15, buyer_id: 2, amount: 90000000, sold_at: new Date().toISOString(), car_title: 'Kia Morning 2018' },
        ]
    };
    res.json(samples[userId] || []);
});

// Role assignment endpoint removed: returning 410 Gone to indicate feature removed
app.post('/api/admin/users/:id/roles', async (req, res) => {
    res.status(410).json({ message: 'Role assignment endpoint has been removed' });
});

// Thống kê: số lượng xe theo hãng
app.get('/api/admin/stats/cars-by-make', async (req, res) => {
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        const [rows] = await connection.execute(`
            SELECT mk.name AS make, COUNT(*) AS total
            FROM cars c
            JOIN makes mk ON c.make_id = mk.id
            WHERE c.status = 'available'
            GROUP BY mk.name
            ORDER BY total DESC
        `);
        res.status(200).json(rows);
    } catch (error) {
        console.error('Lỗi khi lấy stats cars-by-make:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally { if (connection) await connection.end(); }
});

// Dev-only: ensure optional user columns exist (avatar_url, phone_number, address)
// Accessible only when NODE_ENV=development or with ?force=1
app.post('/api/admin/migrate/users-add-optional-cols', async (req, res) => {
    if (process.env.NODE_ENV !== 'development' && req.query.force !== '1') {
        return res.status(403).json({ message: 'Not allowed' });
    }
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        const optCols = [
            { name: 'avatar_url', ddl: "ALTER TABLE users ADD COLUMN avatar_url VARCHAR(255) NULL" },
            { name: 'phone_number', ddl: "ALTER TABLE users ADD COLUMN phone_number VARCHAR(64) NULL" },
            { name: 'address', ddl: "ALTER TABLE users ADD COLUMN address VARCHAR(255) NULL" }
        ];
        const results = [];
        for (const c of optCols) {
            try {
                const [col] = await connection.execute('SHOW COLUMNS FROM users LIKE ?', [c.name]);
                if (!Array.isArray(col) || col.length === 0) {
                    await connection.execute(c.ddl);
                    results.push({ column: c.name, added: true });
                } else {
                    results.push({ column: c.name, added: false });
                }
            } catch (e) {
                results.push({ column: c.name, error: e && e.message ? e.message : String(e) });
            }
        }
        res.status(200).json({ ok: true, results });
    } catch (e) {
        console.error('Migration endpoint error:', e && e.stack ? e.stack : e);
        res.status(500).json({ ok: false, error: e && e.message ? e.message : String(e) });
    } finally { if (connection) await connection.end(); }
});

    // Revenue reporting endpoints removed. Re-implement from scratch as needed.

// Showrooms CRUD
app.get('/api/admin/showrooms', async (req, res) => {
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        const cols = await getShowroomColumns(connection);
        const selectCols = ['id', 'name', 'address', 'phone'];
        if (cols.includes('latitude')) selectCols.push('latitude');
        if (cols.includes('longitude')) selectCols.push('longitude');

        const sql = `SELECT ${selectCols.join(', ')} FROM showrooms ORDER BY id`;
        const [rows] = await connection.execute(sql);
        res.status(200).json(rows);
    } catch (error) {
        console.error('Lỗi khi lấy showrooms:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally { if (connection) await connection.end(); }
});

app.post('/api/admin/showrooms', async (req, res) => {
    const { name, address, phone, latitude, longitude } = req.body;
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        const cols = await getShowroomColumns(connection);
        const hasLat = cols.includes('latitude');
        const hasLng = cols.includes('longitude');

        if (hasLat && hasLng) {
            const lat = latitude === '' ? null : latitude;
            const lng = longitude === '' ? null : longitude;
            const [result] = await connection.execute('INSERT INTO showrooms (name, address, phone, latitude, longitude) VALUES (?, ?, ?, ?, ?)', [name, address, phone, lat, lng]);
            res.status(201).json({ id: result.insertId });
        } else {
            const [result] = await connection.execute('INSERT INTO showrooms (name, address, phone) VALUES (?, ?, ?)', [name, address, phone]);
            res.status(201).json({ id: result.insertId });
        }
    } catch (error) {
        console.error('Lỗi khi thêm showroom:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally { if (connection) await connection.end(); }
});

app.put('/api/admin/showrooms/:id', async (req, res) => {
    const id = req.params.id; const { name, address, phone, latitude, longitude } = req.body;
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        const cols = await getShowroomColumns(connection);
        const hasLat = cols.includes('latitude');
        const hasLng = cols.includes('longitude');

        if (hasLat && hasLng) {
            const lat = latitude === '' ? null : latitude;
            const lng = longitude === '' ? null : longitude;
            await connection.execute('UPDATE showrooms SET name = ?, address = ?, phone = ?, latitude = ?, longitude = ? WHERE id = ?', [name, address, phone, lat, lng, id]);
        } else {
            await connection.execute('UPDATE showrooms SET name = ?, address = ?, phone = ? WHERE id = ?', [name, address, phone, id]);
        }
        res.status(200).json({ message: 'Updated' });
    } catch (error) {
        console.error('Lỗi khi cập nhật showroom:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally { if (connection) await connection.end(); }
});

app.delete('/api/admin/showrooms/:id', async (req, res) => {
    const id = req.params.id; let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        // Check for dependent cars referencing this showroom
        try {
            const [dependentCars] = await connection.execute('SELECT id, title FROM cars WHERE showroom_id = ? LIMIT 10', [id]);
            if (Array.isArray(dependentCars) && dependentCars.length > 0) {
                const [cntRows] = await connection.execute('SELECT COUNT(*) AS cnt FROM cars WHERE showroom_id = ?', [id]);
                const cnt = (Array.isArray(cntRows) && cntRows.length > 0) ? cntRows[0].cnt : dependentCars.length;
                return res.status(409).json({
                    message: 'Không thể xóa showroom: tồn tại xe tham chiếu. Vui lòng di chuyển hoặc xóa các xe này trước khi xóa showroom.',
                    dependentCarsCount: cnt,
                    sampleDependentCars: dependentCars
                });
            }
        } catch (e) {
            console.warn('Warning while checking dependent cars for showroom deletion:', e && e.message ? e.message : e);
        }

        const [result] = await connection.execute('DELETE FROM showrooms WHERE id = ?', [id]);
        if (result.affectedRows === 0) return res.status(404).json({ message: 'Không tìm thấy showroom' });
        res.status(200).json({ message: 'Deleted' });
    } catch (error) {
        console.error('Lỗi khi xóa showroom:', error);
        if (error && error.errno === 1451) {
            return res.status(409).json({ message: 'Không thể xóa showroom: có bản ghi tham chiếu (foreign key). Xem logs để biết chi tiết.' });
        }
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally { if (connection) await connection.end(); }
});

// Makes (hãng xe) CRUD
app.get('/api/admin/makes', async (req, res) => {
    let connection;
    try {
        console.log('DEBUG: /api/admin/makes GET called');
        connection = await mysql.createConnection(dbConfig);
        const [rows] = await connection.execute('SELECT id, name FROM makes ORDER BY id');
        res.status(200).json(rows);
    } catch (error) {
        console.error('Lỗi khi lấy makes:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally { if (connection) await connection.end(); }
});

// Models (dòng xe) - CRUD associated with makes
app.get('/api/admin/makes/:makeId/models', async (req, res) => {
    const makeId = req.params.makeId;
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        const [rows] = await connection.execute('SELECT id, make_id, name FROM models WHERE make_id = ? ORDER BY id', [makeId]);
        res.status(200).json(rows);
    } catch (error) {
        console.error('Lỗi khi lấy models cho make:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally { if (connection) await connection.end(); }
});

app.post('/api/admin/makes/:makeId/models', async (req, res) => {
    const makeId = req.params.makeId;
    const { name } = req.body;
    if (!name || name.toString().trim() === '') return res.status(400).json({ message: 'Tên dòng xe bắt buộc' });
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        const [result] = await connection.execute('INSERT INTO models (make_id, name) VALUES (?, ?)', [makeId, name]);
        const [rows] = await connection.execute('SELECT id, make_id, name FROM models WHERE id = ?', [result.insertId]);
        res.status(201).json(rows[0]);
    } catch (error) {
        console.error('Lỗi khi tạo model:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally { if (connection) await connection.end(); }
});

app.put('/api/admin/models/:id', async (req, res) => {
    const id = req.params.id; const { name } = req.body;
    if (!name || name.toString().trim() === '') return res.status(400).json({ message: 'Tên dòng xe bắt buộc' });
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        const [result] = await connection.execute('UPDATE models SET name = ? WHERE id = ?', [name, id]);
        if (result.affectedRows === 0) return res.status(404).json({ message: 'Không tìm thấy dòng xe' });
        const [rows] = await connection.execute('SELECT id, make_id, name FROM models WHERE id = ?', [id]);
        res.status(200).json(rows[0]);
    } catch (error) {
        console.error('Lỗi khi cập nhật model:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally { if (connection) await connection.end(); }
});

app.delete('/api/admin/models/:id', async (req, res) => {
    const id = req.params.id;
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        await connection.execute('DELETE FROM models WHERE id = ?', [id]);
        res.status(200).json({ message: 'Deleted' });
    } catch (error) {
        console.error('Lỗi khi xóa model:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally { if (connection) await connection.end(); }
});

app.post('/api/admin/makes', async (req, res) => {
    const { name } = req.body;
    console.log('DEBUG: /api/admin/makes POST payload:', req.body);
    if (!name || name.toString().trim() === '') return res.status(400).json({ message: 'Tên hãng bắt buộc' });
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        const [result] = await connection.execute('INSERT INTO makes (name) VALUES (?)', [name]);
        const [rows] = await connection.execute('SELECT id, name FROM makes WHERE id = ?', [result.insertId]);
        res.status(201).json(rows[0]);
    } catch (error) {
        console.error('Lỗi khi tạo make:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally { if (connection) await connection.end(); }
});

app.put('/api/admin/makes/:id', async (req, res) => {
    const id = req.params.id;
    const { name } = req.body;
    if (!name || name.toString().trim() === '') return res.status(400).json({ message: 'Tên hãng bắt buộc' });
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        const [result] = await connection.execute('UPDATE makes SET name = ? WHERE id = ?', [name, id]);
        if (result.affectedRows === 0) return res.status(404).json({ message: 'Không tìm thấy hãng' });
        const [rows] = await connection.execute('SELECT id, name FROM makes WHERE id = ?', [id]);
        res.status(200).json(rows[0]);
    } catch (error) {
        console.error('Lỗi khi cập nhật make:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally { if (connection) await connection.end(); }
});

app.delete('/api/admin/makes/:id', async (req, res) => {
    const id = req.params.id;
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        // Check for dependent cars that reference this make to avoid FK errors
        try {
            const [dependentCars] = await connection.execute('SELECT id, title FROM cars WHERE make_id = ? LIMIT 10', [id]);
            if (Array.isArray(dependentCars) && dependentCars.length > 0) {
                const [cntRows] = await connection.execute('SELECT COUNT(*) AS cnt FROM cars WHERE make_id = ?', [id]);
                const cnt = (Array.isArray(cntRows) && cntRows.length > 0) ? cntRows[0].cnt : dependentCars.length;
                return res.status(409).json({
                    message: 'Không thể xóa hãng: tồn tại xe tham chiếu. Vui lòng xóa hoặc chuyển showroom/hãng cho các xe này trước khi xóa hãng.',
                    dependentCarsCount: cnt,
                    sampleDependentCars: dependentCars
                });
            }
        } catch (e) {
            // If the cars table is missing or another error occurs, log and continue to attempt delete
            console.warn('Warning while checking dependent cars for make deletion:', e && e.message ? e.message : e);
        }

        // Also check models that reference the make
        try {
            const [dependentModels] = await connection.execute('SELECT id, name FROM models WHERE make_id = ? LIMIT 10', [id]);
            if (Array.isArray(dependentModels) && dependentModels.length > 0) {
                const [cntRows2] = await connection.execute('SELECT COUNT(*) AS cnt FROM models WHERE make_id = ?', [id]);
                const cnt2 = (Array.isArray(cntRows2) && cntRows2.length > 0) ? cntRows2[0].cnt : dependentModels.length;
                return res.status(409).json({
                    message: 'Không thể xóa hãng: tồn tại mẫu xe (models) tham chiếu. Vui lòng xóa hoặc chuyển các mẫu này trước khi xóa hãng.',
                    dependentModelsCount: cnt2,
                    sampleDependentModels: dependentModels
                });
            }
        } catch (e) {
            console.warn('Warning while checking dependent models for make deletion:', e && e.message ? e.message : e);
        }

        // Support force-delete via ?force=1 or ?force=true which attempts to
        // remove dependent rows (cars, models, orders, car_images) in a
        // transaction. This is a best-effort destructive operation.
        const force = req.query && (req.query.force === '1' || req.query.force === 'true');
        if (force) {
            await connection.beginTransaction();
            try {
                // collect car ids referencing this make
                let carIds = [];
                try {
                    const [cars] = await connection.execute('SELECT id FROM cars WHERE make_id = ?', [id]);
                    if (Array.isArray(cars) && cars.length > 0) carIds = cars.map(c => c.id);
                } catch (e) {
                    console.warn('Warning while collecting cars for force-delete:', e && e.message ? e.message : e);
                }

                if (carIds.length > 0) {
                    const placeholders = carIds.map(() => '?').join(',');
                    // delete orders referencing these cars (best-effort)
                    try { await connection.execute(`DELETE FROM orders WHERE car_id IN (${placeholders})`, carIds); } catch (e) { console.warn('Ignored error deleting orders for force-delete:', e && e.message ? e.message : e); }
                    // delete car images
                    try { await connection.execute(`DELETE FROM car_images WHERE car_id IN (${placeholders})`, carIds); } catch (e) { console.warn('Ignored error deleting car_images for force-delete:', e && e.message ? e.message : e); }
                    // delete cars themselves
                    try { await connection.execute(`DELETE FROM cars WHERE id IN (${placeholders})`, carIds); } catch (e) { console.warn('Ignored error deleting cars for force-delete:', e && e.message ? e.message : e); }
                }

                // delete models for this make
                try { await connection.execute('DELETE FROM models WHERE make_id = ?', [id]); } catch (e) { console.warn('Ignored error deleting models for force-delete:', e && e.message ? e.message : e); }

                // finally delete the make
                const [r] = await connection.execute('DELETE FROM makes WHERE id = ?', [id]);
                if (!r || r.affectedRows === 0) {
                    await connection.rollback();
                    return res.status(404).json({ message: 'Không tìm thấy hãng' });
                }
                await connection.commit();
                return res.status(200).json({ message: 'Deleted (force)', deletedCars: carIds.length });
            } catch (e) {
                await connection.rollback();
                console.error('Error during force-delete of make:', e);
                return res.status(500).json({ message: 'Lỗi khi xóa (force-delete) - rollback' });
            }
        }

        const [result] = await connection.execute('DELETE FROM makes WHERE id = ?', [id]);
        if (result.affectedRows === 0) return res.status(404).json({ message: 'Không tìm thấy hãng' });
        res.status(200).json({ message: 'Deleted' });
    } catch (error) {
        console.error('Lỗi khi xóa make:', error);
        // If it's a FK constraint error, return a more helpful message
        if (error && error.errno === 1451) {
            return res.status(409).json({ message: 'Không thể xóa hãng: có bản ghi tham chiếu (foreign key). Xem logs để biết chi tiết.' });
        }
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally { if (connection) await connection.end(); }
});

// User management: block/unblock
app.post('/api/admin/users/:id/block', async (req, res) => {
    const id = req.params.id; const { block } = req.body; let connection;
    try { connection = await mysql.createConnection(dbConfig); await connection.execute('UPDATE users SET is_blocked = ? WHERE id = ?', [block ? 1 : 0, id]); res.status(200).json({ message: 'Updated' }); }
    catch (error) { console.error('Lỗi khi block user:', error); res.status(500).json({ message: 'Lỗi máy chủ nội bộ' }); }
    finally { if (connection) await connection.end(); }
});

// Lấy danh sách user cho admin
app.get('/api/admin/users', async (req, res) => {
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        console.log('DEBUG: Đang truy vấn danh sách user...');

        // Kiểm tra xem các cột tùy chọn có tồn tại không (tránh lỗi khi schema khác nhau)
        const [isBlockedCol] = await connection.execute("SHOW COLUMNS FROM users LIKE 'is_blocked'");
        const hasIsBlocked = Array.isArray(isBlockedCol) && isBlockedCol.length > 0;
        const [fullNameCol] = await connection.execute("SHOW COLUMNS FROM users LIKE 'full_name'");
        const hasFullName = Array.isArray(fullNameCol) && fullNameCol.length > 0;
        console.log('DEBUG: is_blocked column exists =', hasIsBlocked, 'full_name exists =', hasFullName);

        // Build select query dynamically based on available columns
        const cols = ['id', 'username', 'email'];
        if (hasFullName) cols.push('full_name');
        if (hasIsBlocked) cols.push('is_blocked');
        const selectQuery = `SELECT ${cols.join(', ')} FROM users ORDER BY id`;

        // if users table missing, return empty
        const [usersTable] = await connection.execute("SHOW TABLES LIKE 'users'");
        if (!Array.isArray(usersTable) || usersTable.length === 0) {
            console.log('DEBUG: users table missing');
            return res.status(200).json([]);
        }

        const [users] = await connection.execute(selectQuery);
        console.log('DEBUG: Kết quả users count =', Array.isArray(users) ? users.length : 0);

        // Lấy roles cho từng user; nếu cột is_blocked không có, thêm mặc định = 0
        for (const user of users) {
            if (!hasIsBlocked) {
                user.is_blocked = 0;
            }
            try {
                const [roleRows] = await connection.execute(`
                    SELECT r.id, r.name, r.description
                    FROM roles r
                    JOIN user_roles ur ON ur.role_id = r.id
                    WHERE ur.user_id = ?
                `, [user.id]);
                user.roles = roleRows;
                console.log(`DEBUG: Roles cho user ${user.username}:`, roleRows.length);
            } catch (e) {
                console.error(`DEBUG: Lỗi khi lấy roles cho user ${user.username}:`, e);
                user.roles = [];
            }
        }

        res.status(200).json(users);
    } catch (error) {
        console.error('Lỗi khi lấy danh sách user:', error);
        if (error && error.stack) console.error(error.stack);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally { if (connection) await connection.end(); }
});

// Xóa user khỏi hệ thống (admin)
app.delete('/api/admin/users/:id', async (req, res) => {
    const id = req.params.id;
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        // Perform deletions in a transaction and remove dependent rows first to
        // avoid foreign-key constraint failures (orders may reference users.user_id
        // without ON DELETE CASCADE in some schemas).
        await connection.beginTransaction();

        // Delete orders and other dependent rows that do not cascade automatically
        try {
            await connection.execute('DELETE FROM orders WHERE user_id = ?', [id]);
        } catch (e) {
            // ignore if orders table missing or other error will be handled by outer catch
            console.log('Ignored error deleting orders for user:', e && e.message ? e.message : e);
        }

        // Remove user_roles mapping if table present
        try {
            await connection.execute('DELETE FROM user_roles WHERE user_id = ?', [id]);
        } catch (e) {
            // ignore if user_roles table missing
            console.log('Ignored error deleting user_roles for user:', e && e.message ? e.message : e);
        }

        // After attempting to remove common dependents, check for any remaining
        // referencing rows in other tables that may block deletion (e.g., ticket_replies, support_tickets, sales)
        try {
            const dependChecks = [];
            // support_tickets
            try {
                const [r1] = await connection.execute('SELECT COUNT(*) AS cnt FROM support_tickets WHERE user_id = ?', [id]);
                dependChecks.push({ table: 'support_tickets', cnt: r1[0].cnt });
            } catch (e) {}
            // ticket_replies
            try {
                const [r2] = await connection.execute('SELECT COUNT(*) AS cnt FROM ticket_replies WHERE user_id = ?', [id]);
                dependChecks.push({ table: 'ticket_replies', cnt: r2[0].cnt });
            } catch (e) {}
            // sales
            try {
                const [r3] = await connection.execute('SELECT COUNT(*) AS cnt FROM sales WHERE buyer_id = ?', [id]);
                dependChecks.push({ table: 'sales', cnt: r3[0].cnt });
            } catch (e) {}

            const blocking = dependChecks.filter(d => typeof d.cnt === 'number' && d.cnt > 0);
            if (blocking.length > 0) {
                await connection.rollback();
                return res.status(409).json({ message: 'Không thể xóa user: tồn tại bản ghi tham chiếu.', details: blocking });
            }
        } catch (e) {
            // If checking failed, continue — the delete attempt below will surface errors
            console.log('Warning: dependent checks failed when deleting user:', e && e.message ? e.message : e);
        }

        // Support tickets and ticket_replies use ON DELETE CASCADE in migrations, so
        // they will be removed automatically when deleting the user. If schema lacks
        // cascade, the explicit deletes above help avoid constraint issues.

        // Finally delete the user
        const [result] = await connection.execute('DELETE FROM users WHERE id = ?', [id]);
        if (result.affectedRows === 0) {
            await connection.rollback();
            return res.status(404).json({ message: 'Không tìm thấy user' });
        }

        await connection.commit();
        res.status(200).json({ message: 'Đã xóa user thành công' });
    } catch (error) {
        console.error('Lỗi khi xóa user:', error);
        if (error && error.errno === 1451) {
            return res.status(409).json({ message: 'Không thể xóa user: có bản ghi tham chiếu (foreign key). Xem logs để biết chi tiết.' });
        }
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally { if (connection) await connection.end(); }
});

// Lấy chi tiết user cho admin
app.get('/api/admin/users/:id', async (req, res) => {
    const id = req.params.id;
    let connection;
    try {
    connection = await mysql.createConnection(dbConfig);
    // include full_name if present in schema
    const [fullNameCol] = await connection.execute("SHOW COLUMNS FROM users LIKE 'full_name'");
    const hasFullName = Array.isArray(fullNameCol) && fullNameCol.length > 0;
    const cols = ['id', 'username', 'email'];
    if (hasFullName) cols.push('full_name');
    // include is_blocked if present
    const [isBlockedCol] = await connection.execute("SHOW COLUMNS FROM users LIKE 'is_blocked'");
    const hasIsBlocked = Array.isArray(isBlockedCol) && isBlockedCol.length > 0;
    if (hasIsBlocked) cols.push('is_blocked');
    const sql = `SELECT ${cols.join(', ')} FROM users WHERE id = ?`;
    const [users] = await connection.execute(sql, [id]);
        if (users.length === 0) return res.status(404).json({ message: 'Không tìm thấy user' });
        const user = users[0];
        try {
            const [roleRows] = await connection.execute(`
                SELECT r.id, r.name, r.description
                FROM roles r
                JOIN user_roles ur ON ur.role_id = r.id
                WHERE ur.user_id = ?
            `, [user.id]);
            user.roles = roleRows;
        } catch (e) {
            user.roles = [];
        }
        res.status(200).json(user);
    } catch (error) {
        console.error('Lỗi khi lấy chi tiết user:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally { if (connection) await connection.end(); }
});

// Lấy lịch sử mua hàng (sales) của user
app.get('/api/admin/users/:id/sales', async (req, res) => {
    const id = req.params.id;
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        let debugInfo = {}; // For debugging

        // Try sales table first
        try {
            const [tbl] = await connection.execute("SHOW TABLES LIKE 'sales'");
            debugInfo.salesTableExists = Array.isArray(tbl) && tbl.length > 0;
            if (!debugInfo.salesTableExists) {
                console.log('DEBUG: sales table missing');
            } else {
                const [count] = await connection.execute("SELECT COUNT(*) as count FROM sales");
                debugInfo.salesCount = count[0].count;
                console.log('DEBUG: sales table has', debugInfo.salesCount, 'records');
            }
        } catch (e) {
            debugInfo.salesTableError = e.message;
            console.log('DEBUG: Error checking sales table:', e.message);
        }

        // Try orders table
        try {
            const [tbl] = await connection.execute("SHOW TABLES LIKE 'orders'");
            debugInfo.ordersTableExists = Array.isArray(tbl) && tbl.length > 0;
            if (!debugInfo.ordersTableExists) {
                console.log('DEBUG: orders table missing');
            } else {
                const [count] = await connection.execute("SELECT COUNT(*) as count FROM orders");
                debugInfo.ordersCount = count[0].count;
                console.log('DEBUG: orders table has', debugInfo.ordersCount, 'records');
            }
        } catch (e) {
            debugInfo.ordersTableError = e.message;
            console.log('DEBUG: Error checking orders table:', e.message);
        }

        let result = [];

        // Try sales first if it exists
        if (debugInfo.salesTableExists) {
            const [rows] = await connection.execute(`
                SELECT s.id, s.car_id, s.buyer_id, s.amount, s.sold_at, c.title as car_title
                FROM sales s
                LEFT JOIN cars c ON s.car_id = c.id
                WHERE s.buyer_id = ?
                ORDER BY s.sold_at DESC
            `, [id]);
            
            if (Array.isArray(rows) && rows.length > 0) {
                console.log('DEBUG: Found', rows.length, 'records in sales table');
                result = rows;
            }
        }

        // If no sales found, try orders
        if (result.length === 0 && debugInfo.ordersTableExists) {
            // Return orders for the user regardless of status (except cancelled),
            // so admin can see purchases in all intermediate states. Previously
            // only 'confirmed' and 'completed' were shown which hid 'pending'
            // orders that users had created.
            const [ords] = await connection.execute(`
                SELECT o.id, o.car_id, o.user_id AS buyer_id, o.amount, o.created_at AS sold_at, c.title as car_title, o.status
                FROM orders o
                LEFT JOIN cars c ON o.car_id = c.id
                WHERE o.user_id = ? AND (o.status IS NULL OR o.status <> 'cancelled')
                ORDER BY o.created_at DESC
            `, [id]);

            if (Array.isArray(ords) && ords.length > 0) {
                console.log('DEBUG: Found', ords.length, 'records in orders table');
                result = ords;
            }
        }

        // If still no results, use inline mock data for testing (avoid external fetch dependency)
        if (result.length === 0) {
            console.log('DEBUG: No records found in either table. Debug info:', JSON.stringify(debugInfo, null, 2));
            try {
                const uid = parseInt(id, 10) || 0;
                const mockSamples = {
                    1: [
                        { id: 101, car_id: 10, buyer_id: 1, amount: 150000000, sold_at: new Date().toISOString(), car_title: 'Toyota Corolla 2020' },
                        { id: 102, car_id: 12, buyer_id: 1, amount: 220000000, sold_at: new Date().toISOString(), car_title: 'Honda Civic 2019' }
                    ],
                    2: [
                        { id: 201, car_id: 15, buyer_id: 2, amount: 90000000, sold_at: new Date().toISOString(), car_title: 'Kia Morning 2018' }
                    ]
                };
                if (Array.isArray(mockSamples[uid]) && mockSamples[uid].length > 0) {
                    console.log('DEBUG: Using inline mock data with', mockSamples[uid].length, 'records for user', uid);
                    result = mockSamples[uid];
                }
            } catch (e) {
                console.log('DEBUG: Inline mock creation failed:', e && e.message ? e.message : e);
            }
        }

        res.status(200).json(result);
    } catch (error) {
        console.error('Lỗi khi lấy sales của user:', error);
        res.status(500).json({ 
            message: 'Lỗi máy chủ nội bộ',
            error: process.env.NODE_ENV === 'development' ? error.message : undefined
        });
    } finally { if (connection) await connection.end(); }
});

// Delete-purchase-history endpoint removed: return 410 Gone
app.delete('/api/admin/users/:id/sales', async (req, res) => {
    res.status(410).json({ message: 'Delete purchase history endpoint has been removed' });
});

// DELETE a single order by id (admin)
app.delete('/api/admin/orders/:id', async (req, res) => {
    const id = req.params.id;
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        let deletedOrders = 0;

        // Try delete from orders table if exists
        try {
            const [tbl] = await connection.execute("SHOW TABLES LIKE 'orders'");
            if (Array.isArray(tbl) && tbl.length > 0) {
                const [r] = await connection.execute('DELETE FROM orders WHERE id = ?', [id]);
                deletedOrders = r.affectedRows || 0;
            }
        } catch (e) {
            console.log('Ignored error when deleting single order:', e && e.message ? e.message : e);
        }

        res.status(200).json({ message: 'Deleted order', deletedOrders });
    } catch (error) {
        console.error('Lỗi khi xóa đơn hàng:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally {
        if (connection) await connection.end();
    }
});

// Promote/demote user to role via earlier endpoint /api/admin/users/:id/roles

// Export sales removed along with revenue reporting.

// ----------------- End admin endpoints -----------------
// Tạo ticket hỗ trợ mới
app.post('/api/support', async (req, res) => {
    if (!req.user || !req.user.id) {
        return res.status(401).json({ message: 'Chưa đăng nhập hoặc token không hợp lệ' });
    }
    const { subject, message } = req.body;
    if (!subject || !message) {
        return res.status(400).json({ message: 'Thiếu tiêu đề hoặc nội dung' });
    }
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        const [result] = await connection.execute(
            'INSERT INTO support_tickets (user_id, subject, message, status, created_at) VALUES (?, ?, ?, ?, NOW())',
            [req.user.id, subject, message, 'new']
        );
        const ticketId = result.insertId;
        const [rows] = await connection.execute('SELECT * FROM support_tickets WHERE id = ?', [ticketId]);
        res.status(201).json(rows[0]);
    } catch (error) {
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally {
        if (connection) await connection.end();
    }
});

// Lấy danh sách ticket hỗ trợ của user
app.get('/api/support', async (req, res) => {
    if (!req.user || !req.user.id) {
        return res.status(401).json({ message: 'Chưa đăng nhập hoặc token không hợp lệ' });
    }
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        const [rows] = await connection.execute(
            'SELECT * FROM support_tickets WHERE user_id = ? ORDER BY created_at DESC',
            [req.user.id]
        );
        res.status(200).json(rows);
    } catch (error) {
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally {
        if (connection) await connection.end();
    }
});

// Lấy chi tiết một ticket cho user (kèm phản hồi mới nhất từ admin nếu có)
app.get('/api/support/:id', async (req, res) => {
    if (!req.user || !req.user.id) return res.status(401).json({ message: 'Chưa đăng nhập hoặc token không hợp lệ' });
    const ticketId = req.params.id;
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        const [tickets] = await connection.execute('SELECT * FROM support_tickets WHERE id = ?', [ticketId]);
        if (!Array.isArray(tickets) || tickets.length === 0) return res.status(404).json({ message: 'Ticket không tồn tại' });
        const ticket = tickets[0];
        if (ticket.user_id !== req.user.id) return res.status(403).json({ message: 'Bạn không có quyền xem ticket này' });

        // Fetch all replies for this ticket (so the user can see the full conversation)
        try {
            const [replies] = await connection.execute(`
                SELECT tr.*, u.username, u.email,
                       (SELECT GROUP_CONCAT(name) FROM user_roles ur JOIN roles r ON ur.role_id = r.id WHERE ur.user_id = u.id) as roles
                FROM ticket_replies tr
                JOIN users u ON tr.user_id = u.id
                WHERE tr.ticket_id = ?
                ORDER BY tr.created_at ASC
            `, [ticketId]);
            ticket.replies = replies;

            // Also derive a convenience 'response' and 'resolved_at' from the latest admin-like reply
            if (Array.isArray(replies) && replies.length > 0) {
                const latest = replies[replies.length - 1];
                const roles = (latest.roles || '').toString();
                const isAdminRole = roles.split(',').map(r => r.trim()).filter(Boolean).includes('admin');
                const isFromOtherUser = (latest.user_id && latest.user_id !== ticket.user_id);
                if (isAdminRole || isFromOtherUser) {
                    ticket.response = latest.message;
                    ticket.resolved_at = latest.created_at;
                }
            }
        } catch (e) {
            console.warn('Warning: could not lookup replies for user ticket detail:', e && e.message ? e.message : e);
        }

        res.status(200).json(ticket);
    } catch (e) {
        console.error('Lỗi khi lấy chi tiết ticket (user):', e);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally {
        if (connection) await connection.end();
    }
});

// User: reply to a ticket (add a reply as the ticket owner)
app.post('/api/support/:id/reply', async (req, res) => {
    if (!req.user || !req.user.id) return res.status(401).json({ message: 'Chưa đăng nhập hoặc token không hợp lệ' });
    const ticketId = req.params.id;
    const { message } = req.body;
    if (!message || message.toString().trim() === '') return res.status(400).json({ message: 'Thiếu nội dung phản hồi' });
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        // Ensure ticket exists and belongs to the requester
        const [rows] = await connection.execute('SELECT user_id FROM support_tickets WHERE id = ?', [ticketId]);
        if (!Array.isArray(rows) || rows.length === 0) return res.status(404).json({ message: 'Ticket không tồn tại' });
        const ownerId = rows[0].user_id;
        if (ownerId !== req.user.id) return res.status(403).json({ message: 'Bạn không có quyền phản hồi ticket này' });

        const [r] = await connection.execute('INSERT INTO ticket_replies (ticket_id, user_id, message, created_at) VALUES (?, ?, ?, NOW())', [ticketId, req.user.id, message]);
        res.status(201).json({ message: 'Đã gửi phản hồi', replyId: r.insertId });
    } catch (e) {
        console.error('Error replying to ticket (user):', e);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally {
        if (connection) await connection.end();
    }
});

// User: clear ticket status (set status to NULL)
app.delete('/api/support/:id/status', async (req, res) => {
    if (!req.user || !req.user.id) return res.status(401).json({ message: 'Chưa đăng nhập hoặc token không hợp lệ' });
    const ticketId = req.params.id;
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        const [rows] = await connection.execute('SELECT user_id FROM support_tickets WHERE id = ?', [ticketId]);
        if (!Array.isArray(rows) || rows.length === 0) return res.status(404).json({ message: 'Ticket không tồn tại' });
        const ownerId = rows[0].user_id;
        if (ownerId !== req.user.id) return res.status(403).json({ message: 'Bạn không có quyền thực hiện hành động này' });

        const [r] = await connection.execute('UPDATE support_tickets SET status = NULL WHERE id = ? AND user_id = ?', [ticketId, req.user.id]);
        res.status(200).json({ message: 'Đã xóa trạng thái', updated: r.affectedRows || 0 });
    } catch (e) {
        console.error('Error clearing ticket status (user):', e);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally {
        if (connection) await connection.end();
    }
});

// Delete a user's support ticket (user may delete their own ticket)
app.delete('/api/support/:id', async (req, res) => {
    if (!req.user || !req.user.id) return res.status(401).json({ message: 'Chưa đăng nhập hoặc token không hợp lệ' });
    const ticketId = req.params.id;
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        // Ensure ticket exists and belongs to the requester
        const [rows] = await connection.execute('SELECT user_id FROM support_tickets WHERE id = ?', [ticketId]);
        if (!Array.isArray(rows) || rows.length === 0) return res.status(404).json({ message: 'Ticket không tồn tại' });
        const ownerId = rows[0].user_id;
        if (ownerId !== req.user.id) return res.status(403).json({ message: 'Bạn không có quyền xóa ticket này' });

        const [r] = await connection.execute('DELETE FROM support_tickets WHERE id = ? AND user_id = ?', [ticketId, req.user.id]);
        return res.status(200).json({ message: 'Deleted', deleted: r.affectedRows || 0 });
    } catch (e) {
        console.error('Error deleting support ticket:', e);
        return res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally {
        if (connection) await connection.end();
    }
});

// --- User self-service endpoints: profile and change-password ---
// Get current user's profile
app.get('/api/user/profile', async (req, res) => {
    if (!req.user || !req.user.id) return res.status(401).json({ message: 'Chưa đăng nhập hoặc token không hợp lệ' });
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);

        // Defensive: check if optional columns exist (avatar_url, phone_number, address)
        const optionalCols = ['avatar_url', 'phone_number', 'address'];
        const present = {};
        for (const c of optionalCols) {
            try {
                const [colRes] = await connection.execute(`SHOW COLUMNS FROM users LIKE ?`, [c]);
                present[c] = Array.isArray(colRes) && colRes.length > 0;
            } catch (e) {
                present[c] = false;
            }
        }

        const selectCols = ['id', 'username', 'email', 'full_name', 'is_blocked'];
        if (present['phone_number']) selectCols.push('phone_number');
        if (present['address']) selectCols.push('address');
        if (present['avatar_url']) selectCols.push('avatar_url');

        const sql = `SELECT ${selectCols.join(', ')} FROM users WHERE id = ?`;
        const [rows] = await connection.execute(sql, [req.user.id]);
        if (rows.length === 0) return res.status(404).json({ message: 'Không tìm thấy user' });
        const user = rows[0];
        // fetch roles if possible
        try {
            const [roleRows] = await connection.execute(`
                SELECT r.id, r.name, r.description
                FROM roles r
                JOIN user_roles ur ON ur.role_id = r.id
                WHERE ur.user_id = ?
            `, [user.id]);
            user.roles = roleRows;
        } catch (e) {
            user.roles = [];
        }
        res.status(200).json(user);
    } catch (e) {
        console.error('Error /api/user/profile:', e);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally { if (connection) await connection.end(); }
});

// Update current user's profile (supports avatar upload)
app.put('/api/user/profile', upload.single('avatar'), async (req, res) => {
    if (!req.user || !req.user.id) return res.status(401).json({ message: 'Chưa đăng nhập hoặc token không hợp lệ' });
    const { full_name, email, phone_number, address } = req.body;
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        // Ensure optional columns exist (best-effort): avatar_url, phone_number, address
        try {
            const optCols = [
                { name: 'avatar_url', ddl: "ALTER TABLE users ADD COLUMN avatar_url VARCHAR(255) NULL" },
                { name: 'phone_number', ddl: "ALTER TABLE users ADD COLUMN phone_number VARCHAR(64) NULL" },
                { name: 'address', ddl: "ALTER TABLE users ADD COLUMN address VARCHAR(255) NULL" }
            ];
            for (const c of optCols) {
                try {
                    const [col] = await connection.execute('SHOW COLUMNS FROM users LIKE ?', [c.name]);
                    if (!Array.isArray(col) || col.length === 0) {
                        await connection.execute(c.ddl);
                        console.log(`Added missing column ${c.name} to users table`);
                    }
                } catch (innerErr) {
                    // ignore errors for each column; continue
                    console.log(`Ignored error ensuring column ${c.name}:`, innerErr && innerErr.message ? innerErr.message : innerErr);
                }
            }
        } catch (e) {
            console.log('Optional columns ensure ignored:', e && e.message ? e.message : e);
        }

        const updates = [];
        const params = [];
        if (typeof full_name !== 'undefined') { updates.push('full_name = ?'); params.push(full_name || null); }
        if (typeof email !== 'undefined') { updates.push('email = ?'); params.push(email || null); }
        if (typeof phone_number !== 'undefined') { updates.push('phone_number = ?'); params.push(phone_number || null); }
        if (typeof address !== 'undefined') { updates.push('address = ?'); params.push(address || null); }

        if (req.file) {
            const url = `/uploads/${req.file.filename}`;
            updates.push('avatar_url = ?');
            params.push(url);
        }

        if (updates.length > 0) {
            params.push(req.user.id);
            const sql = `UPDATE users SET ${updates.join(', ')} WHERE id = ?`;
            console.log('DEBUG: About to execute user UPDATE:', sql, params);
            try {
                await connection.execute(sql, params);
            } catch (e) {
                console.error('Error executing UPDATE users:', e && e.message ? e.message : e);
                // rethrow so outer catch returns 500
                throw e;
            }
        }

        // return updated user
        const [rows] = await connection.execute('SELECT id, username, email, full_name, phone_number, address, avatar_url FROM users WHERE id = ?', [req.user.id]);
        const user = rows[0] || {};
        try {
            const [roleRows] = await connection.execute(`
                SELECT r.id, r.name, r.description
                FROM roles r
                JOIN user_roles ur ON ur.role_id = r.id
                WHERE ur.user_id = ?
            `, [user.id]);
            user.roles = roleRows;
        } catch (e) {
            user.roles = [];
        }
        res.status(200).json(user);
    } catch (e) {
        console.error('Error PUT /api/user/profile:', e);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally { if (connection) await connection.end(); }
});

// Change password for current user
app.post('/api/auth/change-password', async (req, res) => {
    if (!req.user || !req.user.id) return res.status(401).json({ message: 'Chưa đăng nhập hoặc token không hợp lệ' });
    const { current_password, new_password } = req.body;
    if (!current_password || !new_password) return res.status(400).json({ message: 'Thiếu current_password hoặc new_password' });
    let connection;
    try {
        connection = await mysql.createConnection(dbConfig);
        const [rows] = await connection.execute('SELECT password_hash FROM users WHERE id = ?', [req.user.id]);
        if (rows.length === 0) return res.status(404).json({ message: 'Không tìm thấy user' });
        const user = rows[0];
        const ok = bcrypt.compareSync(current_password, user.password_hash);
        if (!ok) return res.status(400).json({ message: 'Mật khẩu hiện tại không đúng' });
        const salt = bcrypt.genSaltSync(10);
        const hash = bcrypt.hashSync(new_password, salt);
        await connection.execute('UPDATE users SET password_hash = ? WHERE id = ?', [hash, req.user.id]);
        res.status(200).json({ message: 'Đổi mật khẩu thành công' });
    } catch (e) {
        console.error('Error POST /api/auth/change-password:', e);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally { if (connection) await connection.end(); }
});

    // Khởi động server (moved to end to ensure routes are registered)
    // Debug: list all registered routes
    function listRoutes() {
        if (!app._router) return;
        console.log('Registered routes:');
        app._router.stack.forEach((r) => {
            if (r.route && r.route.path) {
                const methods = Object.keys(r.route.methods).join(',').toUpperCase();
                console.log(`${methods} ${r.route.path}`);
            }
        });
    }

    // Try to ensure basic roles and user_roles mappings exist so admin endpoints are stable
    async function ensureRolesAndUserRoles() {
        let conn;
        try {
            conn = await mysql.createConnection(dbConfig);
            const requiredRoles = ['admin', 'user'];
            for (const roleName of requiredRoles) {
                const [rows] = await conn.execute('SELECT id FROM roles WHERE name = ?', [roleName]);
                if (!Array.isArray(rows) || rows.length === 0) {
                    await conn.execute('INSERT INTO roles (name, description) VALUES (?, ?)', [roleName, `${roleName} role`]);
                    console.log('Seeded role:', roleName);
                }
            }

            // If user_roles table exists, synchronize simple mappings from users.role_id to user_roles
            try {
                const [urTable] = await conn.execute("SHOW TABLES LIKE 'user_roles'");
                if (Array.isArray(urTable) && urTable.length > 0) {
                    const [users] = await conn.execute('SELECT id, role_id FROM users WHERE role_id IS NOT NULL');
                    for (const u of users) {
                        if (!u.role_id) continue;
                        await conn.execute('INSERT IGNORE INTO user_roles (user_id, role_id) VALUES (?, ?)', [u.id, u.role_id]);
                    }
                    console.log('Synchronized user_roles from users.role_id for', users.length, 'users');
                } else {
                    console.log('user_roles table not present; skipping sync');
                }
            } catch (e) {
                console.log('Error while syncing user_roles (ignored):', e && e.message ? e.message : e);
            }
        } catch (e) {
            console.error('Error ensuring roles and user_roles at startup:', e && e.stack ? e.stack : e);
        } finally {
            if (conn) await conn.end();
        }
    }

    // run seeding in background (don't block startup)
    ensureRolesAndUserRoles().catch(e => console.error('ensureRolesAndUserRoles failed:', e));

    setTimeout(listRoutes, 800);

    app.listen(port, () => {
        console.log(`Server đang chạy tại http://localhost:${port}`);
        console.log("Đang lắng nghe các yêu cầu...");
    });

    // Keep process alive during debugging to avoid unexpected exit in some environments
    // Remove or adjust in production
    console.log('Setting keep-alive timer to prevent process exit during debugging');
    setInterval(() => {}, 1 << 30);

    // Load order actions API module
    try {
        const orderActions = require('./api/order_actions');
        if (typeof orderActions === 'function') {
            orderActions(app, mysql, dbConfig);
            console.log('Loaded order_actions API module');
        }
    } catch (e) {
        console.error('Failed to load order_actions:', e);
    }

    // Diagnostic: return list of registered routes (for debugging)
    app.get('/routes', (req, res) => {
        const routes = [];
        if (app._router && app._router.stack) {
            app._router.stack.forEach((layer) => {
                if (layer.route && layer.route.path) {
                    const methods = Object.keys(layer.route.methods).map(m => m.toUpperCase()).join(',');
                    routes.push({ path: layer.route.path, methods });
                } else if (layer.name === 'router' && layer.handle && layer.handle.stack) {
                    layer.handle.stack.forEach((l) => {
                        if (l.route && l.route.path) {
                            const methods = Object.keys(l.route.methods).map(m => m.toUpperCase()).join(',');
                            routes.push({ path: l.route.path, methods });
                        }
                    });
                }
            });
        }
        res.json(routes);
    });


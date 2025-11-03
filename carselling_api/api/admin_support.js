// Support ticket endpoints for admin
module.exports = (app, mysql, dbConfig) => {
    // Ensure support tables exist (best-effort). This makes local/dev setups
    // without migrations still usable and avoids throwing SQL errors when
    // endpoints are called. We use IF NOT EXISTS so this is safe to run.
    (async function ensureSupportTables() {
        let conn;
        try {
            conn = await mysql.createConnection(dbConfig);
            await conn.execute(`
                CREATE TABLE IF NOT EXISTS support_tickets (
                    id INT PRIMARY KEY AUTO_INCREMENT,
                    user_id INT NOT NULL,
                    subject VARCHAR(255) NOT NULL,
                    message TEXT NOT NULL,
                    status VARCHAR(32) DEFAULT 'new',
                    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
                ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
            `);

            await conn.execute(`
                CREATE TABLE IF NOT EXISTS ticket_replies (
                    id INT PRIMARY KEY AUTO_INCREMENT,
                    ticket_id INT NOT NULL,
                    user_id INT NOT NULL,
                    message TEXT NOT NULL,
                    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
                ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
            `);

            console.log('Ensured support_tickets and ticket_replies tables exist');
        } catch (e) {
            // Log but don't throw: endpoints will handle missing tables gracefully
            console.warn('Could not ensure support tables (continuing):', e && e.message ? e.message : e);
        } finally {
            if (conn) await conn.end();
        }
    })();
    // Lấy danh sách tất cả tickets (cho admin)
    app.get('/api/admin/support-tickets', async (req, res) => {
        let connection;
        try {
            connection = await mysql.createConnection(dbConfig);
            const [tickets] = await connection.execute(`
                SELECT st.*, u.username, u.email
                FROM support_tickets st
                JOIN users u ON st.user_id = u.id
                ORDER BY st.created_at DESC
            `);

            // Lấy replies cho mỗi ticket
            for (let ticket of tickets) {
                const [replies] = await connection.execute(`
                    SELECT tr.*, u.username, u.email, 
                           (SELECT GROUP_CONCAT(name) FROM user_roles ur 
                            JOIN roles r ON ur.role_id = r.id 
                            WHERE ur.user_id = u.id) as roles
                    FROM ticket_replies tr
                    JOIN users u ON tr.user_id = u.id
                    WHERE tr.ticket_id = ?
                    ORDER BY tr.created_at ASC
                `, [ticket.id]);
                ticket.replies = replies;
            }

            res.status(200).json(tickets);
        } catch (error) {
            console.error('Lỗi khi lấy danh sách tickets:', error);
            res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
        } finally {
            if (connection) await connection.end();
        }
    });

    // Lấy chi tiết một ticket
    app.get('/api/admin/support-tickets/:id', async (req, res) => {
        const ticketId = req.params.id;
        let connection;
        try {
            connection = await mysql.createConnection(dbConfig);
            const [tickets] = await connection.execute(`
                SELECT st.*, u.username, u.email
                FROM support_tickets st
                JOIN users u ON st.user_id = u.id
                WHERE st.id = ?
            `, [ticketId]);

            if (tickets.length === 0) {
                return res.status(404).json({ message: 'Không tìm thấy ticket' });
            }

            const ticket = tickets[0];

            // Lấy replies
            const [replies] = await connection.execute(`
                SELECT tr.*, u.username, u.email,
                       (SELECT GROUP_CONCAT(name) FROM user_roles ur 
                        JOIN roles r ON ur.role_id = r.id 
                        WHERE ur.user_id = u.id) as roles
                FROM ticket_replies tr
                JOIN users u ON tr.user_id = u.id
                WHERE tr.ticket_id = ?
                ORDER BY tr.created_at ASC
            `, [ticketId]);

            ticket.replies = replies;
            res.status(200).json(ticket);
        } catch (error) {
            console.error('Lỗi khi lấy chi tiết ticket:', error);
            res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
        } finally {
            if (connection) await connection.end();
        }
    });

    // Admin trả lời ticket
    app.post('/api/admin/support-tickets/:id/reply', async (req, res) => {
        if (!req.user || !req.user.id || !req.user.roles.includes('admin')) {
            return res.status(403).json({ message: 'Không có quyền truy cập' });
        }

        const ticketId = req.params.id;
        const { message } = req.body;

        if (!message || message.trim() === '') {
            return res.status(400).json({ message: 'Nội dung trả lời không được trống' });
        }

        let connection;
        try {
            connection = await mysql.createConnection(dbConfig);
            
            // Kiểm tra ticket tồn tại
            const [tickets] = await connection.execute(
                'SELECT id, status FROM support_tickets WHERE id = ?',
                [ticketId]
            );

            if (tickets.length === 0) {
                return res.status(404).json({ message: 'Không tìm thấy ticket' });
            }

            // Thêm reply mới
            const [result] = await connection.execute(
                'INSERT INTO ticket_replies (ticket_id, user_id, message) VALUES (?, ?, ?)',
                [ticketId, req.user.id, message]
            );

            // Cập nhật trạng thái ticket nếu đang ở trạng thái 'new'
            if (tickets[0].status === 'new') {
                await connection.execute(
                    'UPDATE support_tickets SET status = ? WHERE id = ?',
                    ['in_progress', ticketId]
                );
            }

            // Lấy thông tin reply vừa tạo
            const [replies] = await connection.execute(`
                SELECT tr.*, u.username, u.email,
                       (SELECT GROUP_CONCAT(name) FROM user_roles ur 
                        JOIN roles r ON ur.role_id = r.id 
                        WHERE ur.user_id = u.id) as roles
                FROM ticket_replies tr
                JOIN users u ON tr.user_id = u.id
                WHERE tr.id = ?
            `, [result.insertId]);

            res.status(201).json(replies[0]);
        } catch (error) {
            console.error('Lỗi khi trả lời ticket:', error);
            res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
        } finally {
            if (connection) await connection.end();
        }
    });

    // Cập nhật trạng thái ticket
    app.put('/api/admin/support-tickets/:id/status', async (req, res) => {
        if (!req.user || !req.user.id || !req.user.roles.includes('admin')) {
            return res.status(403).json({ message: 'Không có quyền truy cập' });
        }

        const ticketId = req.params.id;
        const { status } = req.body;

        if (!status || !['new', 'in_progress', 'resolved', 'closed'].includes(status)) {
            return res.status(400).json({ message: 'Trạng thái không hợp lệ' });
        }

        let connection;
        try {
            connection = await mysql.createConnection(dbConfig);
            
            const [result] = await connection.execute(
                'UPDATE support_tickets SET status = ? WHERE id = ?',
                [status, ticketId]
            );

            if (result.affectedRows === 0) {
                return res.status(404).json({ message: 'Không tìm thấy ticket' });
            }

            res.status(200).json({ message: 'Đã cập nhật trạng thái ticket' });
        } catch (error) {
            console.error('Lỗi khi cập nhật trạng thái ticket:', error);
            res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
        } finally {
            if (connection) await connection.end();
        }
    });
};
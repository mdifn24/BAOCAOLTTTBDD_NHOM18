module.exports = (app, mysql, dbConfig) => {
    // Cart endpoints
app.get('/api/cart', async (req, res) => {
    let connection;
    try {
        console.log('Incoming GET /api/cart; req.user=', req.user);
        if (!req.user || !req.user.id) return res.status(401).json({ message: 'Unauthorized' });
        const userId = req.user.id; // from auth middleware
        connection = await mysql.createConnection(dbConfig);
        const [rows] = await connection.execute(`
            SELECT ci.id, ci.car_id, c.title as car_title, c.price,
                   CONCAT('http://10.0.2.2:3000', 
                         (SELECT image_url FROM car_images WHERE car_id = c.id AND is_thumbnail = TRUE LIMIT 1)
                   ) AS thumbnail_url
            FROM cart_items ci
            JOIN cars c ON ci.car_id = c.id
            WHERE ci.user_id = ?
            ORDER BY ci.created_at DESC
        `, [userId]);
        res.status(200).json(rows);
    } catch (error) {
        console.error('Lỗi khi lấy giỏ hàng:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally {
        if (connection) await connection.end();
    }
});

app.post('/api/cart', async (req, res) => {
    let connection;
    try {
        console.log('Incoming POST /api/cart; req.user=', req.user, 'body=', req.body);
        if (!req.user || !req.user.id) return res.status(401).json({ message: 'Unauthorized' });
        const userId = req.user.id;
        const { car_id } = req.body;

        connection = await mysql.createConnection(dbConfig);
        const [result] = await connection.execute(
            'INSERT INTO cart_items (user_id, car_id) VALUES (?, ?)',
            [userId, car_id]
        );
        console.log('Inserted cart_items id=', result.insertId, 'for user=', userId, 'car=', car_id);
        // Return the newly created cart item id and car id so client can verify
        res.status(201).json({ message: 'Thêm vào giỏ hàng thành công', id: result.insertId, car_id });
    } catch (error) {
        console.error('Lỗi khi thêm vào giỏ hàng:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally {
        if (connection) await connection.end();
    }
});

app.delete('/api/cart/:id', async (req, res) => {
    let connection;
    try {
        console.log('Incoming DELETE /api/cart/:id; req.user=', req.user, 'params=', req.params);
        const userId = req.user.id;
        const cartItemId = req.params.id;

        connection = await mysql.createConnection(dbConfig);
        await connection.execute(
            'DELETE FROM cart_items WHERE id = ? AND user_id = ?',
            [cartItemId, userId]
        );
        res.status(200).json({ message: 'Xóa khỏi giỏ hàng thành công' });
    } catch (error) {
        console.error('Lỗi khi xóa khỏi giỏ hàng:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally {
        if (connection) await connection.end();
    }
});

// Payment QR code generation
app.post('/api/payment/qr', async (req, res) => {
    try {
        console.log('Incoming POST /api/payment/qr; req.user=', req.user, 'body=', req.body);
        const { amount } = req.body;
        // Generate VietQR code
        const qrData = {
            accountNo: "0123456789", // Số tài khoản người bán
            accountName: "NGUYEN VAN A", // Tên tài khoản
            acqId: "970436", // Mã ngân hàng (VCB)
            amount: amount,
            addInfo: `CAR${Date.now()}`, // Mã giao dịch
            template: "compact2",
        };
        
        // In thực tế, bạn sẽ gọi API của VietQR để tạo mã QR
        // Ở đây tạm thời return một đường dẫn mẫu
        const qrUrl = `https://img.vietqr.io/image/${qrData.acqId}-${qrData.accountNo}-${qrData.template}.png?amount=${amount}&addInfo=${qrData.addInfo}&accountName=${qrData.accountName}`;
        
        res.status(200).json({ qr_code: qrUrl });
    } catch (error) {
        console.error('Lỗi khi tạo mã QR:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    }
});

// Orders endpoints
app.post('/api/orders', async (req, res) => {
    let connection;
    try {
        console.log('Incoming POST /api/orders; req.user=', req.user, 'body=', req.body);
        const userId = req.user.id;
    const { cart_item_ids, payment_method, qr_code, buyer_info } = req.body;

        connection = await mysql.createConnection(dbConfig);
        await connection.beginTransaction();

        // Lấy thông tin các xe từ giỏ hàng
        // Sửa lỗi truyền mảng vào IN (?)
        if (!Array.isArray(cart_item_ids) || cart_item_ids.length === 0) {
            throw new Error('cart_item_ids phải là mảng và không được rỗng');
        }
        const placeholders = cart_item_ids.map(() => '?').join(',');
        const [cartItems] = await connection.execute(
            `SELECT ci.*, c.price, c.title
            FROM cart_items ci
            JOIN cars c ON ci.car_id = c.id
            WHERE ci.id IN (${placeholders})`,
            cart_item_ids
        );

        // Tạo đơn hàng cho mỗi xe
        for (const item of cartItems) {
            await connection.execute(`
                INSERT INTO orders (user_id, car_id, amount, payment_method, qr_code, buyer_name, buyer_phone, buyer_address)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            `, [userId, item.car_id, item.price, payment_method, qr_code, (buyer_info && buyer_info.name) || null, (buyer_info && buyer_info.phone) || null, (buyer_info && buyer_info.address) || null]);

            // Cập nhật trạng thái xe
            await connection.execute(
                'UPDATE cars SET status = ? WHERE id = ?',
                ['pending_approval', item.car_id]
            );
        }

        // Xóa items khỏi giỏ hàng
        // Sửa lỗi truyền mảng vào IN (?) cho DELETE
        const delPlaceholders = cart_item_ids.map(() => '?').join(',');
        await connection.execute(
            `DELETE FROM cart_items WHERE id IN (${delPlaceholders})`,
            cart_item_ids
        );

        await connection.commit();
        res.status(201).json({ message: 'Đặt hàng thành công' });
    } catch (error) {
        if (connection) await connection.rollback();
        console.error('Lỗi khi tạo đơn hàng:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally {
        if (connection) await connection.end();
    }
});

app.get('/api/orders', async (req, res) => {
    let connection;
    try {
        console.log('Incoming GET /api/orders; req.user=', req.user);
        const userId = req.user.id;
        connection = await mysql.createConnection(dbConfig);
        
        const [rows] = await connection.execute(`
            SELECT o.*, c.title as car_title, o.buyer_name, o.buyer_phone, o.buyer_address
            FROM orders o
            JOIN cars c ON o.car_id = c.id
            WHERE o.user_id = ?
            ORDER BY o.created_at DESC
        `, [userId]);
        
        res.status(200).json(rows);
    } catch (error) {
        console.error('Lỗi khi lấy đơn hàng:', error);
        res.status(500).json({ message: 'Lỗi máy chủ nội bộ' });
    } finally {
        if (connection) await connection.end();
    }
});
};
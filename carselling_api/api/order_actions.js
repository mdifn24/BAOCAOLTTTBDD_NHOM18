// Handles order-related actions like deletion
module.exports = (app, mysql, dbConfig) => {
    // Delete a single order by ID
    app.delete('/api/orders/:id', async (req, res) => {
        let connection;
        try {
            const orderId = req.params.id;
            const userId = req.user?.id;

            // Must be authenticated
            if (!userId) {
                return res.status(401).json({
                    status: 'error',
                    code: 'AUTH_REQUIRED',
                    message: 'Vui lòng đăng nhập để thực hiện chức năng này'
                });
            }

            connection = await mysql.createConnection(dbConfig);
            
            // First check if order exists and belongs to user
            const [orders] = await connection.execute(
                'SELECT id, user_id, status FROM orders WHERE id = ?',
                [orderId]
            );

            if (orders.length === 0) {
                return res.status(404).json({
                    status: 'error',
                    code: 'ORDER_NOT_FOUND',
                    message: 'Không tìm thấy đơn hàng này'
                });
            }

            const order = orders[0];
            
            // Check ownership - only owner can delete their order
            if (order.user_id !== userId) {
                return res.status(403).json({
                    status: 'error',
                    code: 'NOT_ORDER_OWNER',
                    message: 'Bạn không có quyền xóa đơn hàng này'
                });
            }

            // All checks passed, delete the order
            const [result] = await connection.execute(
                'DELETE FROM orders WHERE id = ? AND user_id = ?',
                [orderId, userId]
            );

            if (result.affectedRows === 0) {
                return res.status(400).json({
                    status: 'error',
                    code: 'DELETE_FAILED',
                    message: 'Không thể xóa đơn hàng'
                });
            }

            res.status(200).json({
                status: 'success',
                message: 'Đã xóa đơn hàng thành công'
            });

        } catch (error) {
            console.error('Error deleting order:', error);
            res.status(500).json({
                status: 'error',
                code: 'SERVER_ERROR',
                message: 'Đã xảy ra lỗi khi xóa đơn hàng'
            });
        } finally {
            if (connection) await connection.end();
        }
    });
};
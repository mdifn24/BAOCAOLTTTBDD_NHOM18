const http = require('http');

function request(options, body) {
  return new Promise((resolve, reject) => {
    const req = http.request(options, (res) => {
      let data = '';
      res.on('data', (chunk) => data += chunk);
      res.on('end', () => {
        resolve({ status: res.statusCode, headers: res.headers, body: data });
      });
    });
    req.on('error', (err) => reject(err));
    if (body) req.write(body);
    req.end();
  });
}

(async () => {
  try {
    const postData = JSON.stringify({ username: 'node_test_user', password: 'Password123!', email: 'node@test.local', full_name: 'Node Test' });
    console.log('Registering test user...');
    const reg = await request({
      hostname: 'localhost', port: 3000, path: '/api/auth/register', method: 'POST', headers: {
        'Content-Type': 'application/json', 'Content-Length': Buffer.byteLength(postData)
      }
    }, postData);

    console.log('Register response status:', reg.status);
    console.log('Register body:', reg.body);
    let token = null;
    try { token = JSON.parse(reg.body).token; } catch (e) { console.error('Failed parse token', e); }

    if (!token) {
      console.error('No token returned; aborting GET /api/cart');
      process.exit(1);
    }

    console.log('Requesting GET /api/cart with token...');
    const cart = await request({
      hostname: 'localhost', port: 3000, path: '/api/cart', method: 'GET', headers: {
        'Authorization': `Bearer ${token}`
      }
    });

    console.log('Cart status:', cart.status);
    console.log('Cart body:', cart.body);
  } catch (e) {
    console.error('Error during test:', e);
  }
})();
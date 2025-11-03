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
    console.log('Fetching cars...');
    const cars = await request({ hostname: 'localhost', port: 3000, path: '/api/cars', method: 'GET' });
    const carList = JSON.parse(cars.body);
    if (!Array.isArray(carList) || carList.length === 0) {
      console.error('No cars available to test');
      process.exit(1);
    }
    const carId = carList[0].id;
    console.log('Using car id:', carId);

    const username = `node_test_${Date.now()}`;
    const postData = JSON.stringify({ username, password: 'Password123!', email: `${username}@test.local`, full_name: 'Node Test' });
    console.log('Registering test user with username', username);
    const reg = await request({ hostname: 'localhost', port: 3000, path: '/api/auth/register', method: 'POST', headers: { 'Content-Type': 'application/json', 'Content-Length': Buffer.byteLength(postData) } }, postData);
    console.log('Register status:', reg.status);
    console.log('Register body:', reg.body);
    const token = JSON.parse(reg.body).token;

    if (!token) {
      console.error('No token returned; aborting');
      process.exit(1);
    }

    console.log('Adding car to cart via POST /api/cart...');
    const addData = JSON.stringify({ car_id: carId });
    const add = await request({ hostname: 'localhost', port: 3000, path: '/api/cart', method: 'POST', headers: { 'Content-Type': 'application/json', 'Content-Length': Buffer.byteLength(addData), 'Authorization': `Bearer ${token}` } }, addData);
    console.log('Add status:', add.status);
    console.log('Add body:', add.body);

    console.log('Fetching GET /api/cart...');
    const cart = await request({ hostname: 'localhost', port: 3000, path: '/api/cart', method: 'GET', headers: { 'Authorization': `Bearer ${token}` } });
    console.log('Cart status:', cart.status);
    console.log('Cart body:', cart.body);

  } catch (e) {
    console.error('Error during test:', e);
  }
})();

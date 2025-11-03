Upload support instructions

This server now supports image uploads for cars. Files are saved to the `uploads/` directory and served at `/uploads/<filename>`.

Steps to enable locally:

1. Install dependency:

   npm install multer

2. Start server:

   node server.js

3. The POST `/api/cars` and PUT `/api/cars/:id` endpoints accept multipart/form-data with fields:
   - thumbnail: single file
   - images: multiple files (array)

4. Example using curl (PowerShell):

   curl -X POST "http://localhost:3000/api/cars" -H "Accept: application/json" -F "title=Test" -F "price=10000" -F "year=2020" -F "mileage=1000" -F "make=Mercedes-Benz" -F "model=E-Class" -F "showroom_id=2" -F "description=desc" -F "thumbnail=@C:\\path\\to\\thumb.jpg" -F "images=@C:\\path\\to\\img1.jpg" -F "images=@C:\\path\\to\\img2.jpg"

5. Note: the server inserts image URLs into `car_images` as `/uploads/<filename>`.

If you want, I can also update the Flutter client to pick images and send multipart requests. 
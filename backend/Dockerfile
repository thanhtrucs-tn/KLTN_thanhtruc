# Image chạy backend SOS Care
FROM node:22-alpine

# development (mặc định, dùng với docker-compose.yml): cài cả nodemon để tự khởi động lại khi sửa code.
# production: docker build --build-arg NODE_ENV=production . → chỉ cài thư viện chạy thật.
ARG NODE_ENV=development
ENV NODE_ENV=$NODE_ENV

# Mọi lệnh bên dưới chạy trong thư mục /app của container
WORKDIR /app

# Copy package.json trước rồi cài thư viện.
# --include=dev: bản production cũng cần sequelize-cli (devDependency) để chạy migration lúc khởi động.
# Chạy thật vẫn dùng NODE_ENV=production, nodemon chỉ nằm trong image mà không được chạy.
# Docker lưu cache từng bước: chỉ khi package.json đổi thì mới cài lại,
# sửa code trong src/ thì build lại rất nhanh.
COPY package.json package-lock.json ./
RUN npm ci --include=dev

# Copy phần code còn lại (trừ những gì có trong .dockerignore)
COPY . .

# Thư mục lưu ảnh upload, cấp quyền cho user "node" để không phải chạy bằng root
RUN mkdir -p public/uploads/avatars && chown -R node:node public

USER node

EXPOSE 8081

# Gọi node trực tiếp (không qua npm) để SIGTERM của Docker tới thẳng ứng dụng → tắt gọn gàng.
# docker-compose.yml ghi đè lệnh này để chạy migration trước và dùng nodemon.
CMD ["node", "src/server.js"]

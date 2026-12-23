FROM node:24-alpine

WORKDIR /app
ENV NODE_ENV=production \
    HOST=0.0.0.0 \
    PORT=4173 \
    LOCAL_OTP=0 \
    DATABASE_PATH=/data/nasaq.sqlite

COPY package.json ./
RUN npm install --omit=dev --no-audit --no-fund
COPY server/ ./server/
COPY build/web/ ./build/web/

RUN mkdir -p /data && chown node:node /data
USER node
EXPOSE 4173
HEALTHCHECK --interval=30s --timeout=5s --start-period=15s --retries=3 CMD node -e "fetch('http://127.0.0.1:4173/health').then(r => process.exit(r.ok ? 0 : 1)).catch(() => process.exit(1))"
CMD ["node", "server/api.mjs"]

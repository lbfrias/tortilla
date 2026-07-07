import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
// @ts-ignore
import { Client } from 'ssh2';

// Middleware for validation API endpoint
const validationApiPlugin = {
  name: 'validation-api',
  configureServer(server: any) {
    server.middlewares.use('/api/validate', async (req: any, res: any) => {
      // Only handle POST requests
      if (req.method !== 'POST') {
        res.statusCode = 405;
        res.end(JSON.stringify({ error: 'Method not allowed' }));
        return;
      }

      // Parse JSON body
      let body = '';
      req.on('data', (chunk: Buffer) => {
        body += chunk.toString();
      });

      req.on('end', async () => {
        try {
          const { command } = JSON.parse(body);

          if (!command) {
            res.statusCode = 400;
            res.end(JSON.stringify({ error: 'Command is required' }));
            return;
          }

          // SSH to test-ssh container
          const conn = new Client();
          let output = '';
          let exitCode = 0;
          let connected = false;

          conn.on('ready', () => {
            connected = true;
            conn.exec(command, (err: Error | null, stream: any) => {
              if (err) {
                res.statusCode = 500;
                res.end(JSON.stringify({
                  success: false,
                  output: err.message,
                  exitCode: -1
                }));
                conn.end();
                return;
              }

              stream.on('close', (code: number) => {
                exitCode = code;
                res.statusCode = 200;
                res.end(JSON.stringify({
                  success: code === 0,
                  output: output.trim(),
                  exitCode: code
                }));
                conn.end();
              });

              stream.on('data', (data: Buffer) => {
                output += data.toString();
              });

              stream.stderr.on('data', (data: Buffer) => {
                output += data.toString();
              });
            });
          });

          conn.on('error', (err: Error) => {
            res.statusCode = 500;
            res.end(JSON.stringify({
              success: false,
              output: err.message,
              exitCode: -1
            }));
          });

          conn.connect({
            host: 'test-ssh',
            port: 22,
            username: 'student',
            password: 'student',
            readyTimeout: 10000,
            algorithms: {
              serverHostKey: ['ssh-ed25519', 'ecdsa-sha2-nistp256', 'ecdsa-sha2-nistp384', 'ecdsa-sha2-nistp521', 'rsa-sha2-512', 'rsa-sha2-256', 'ssh-rsa'],
            },
          });

          // Handle timeout
          const timeout = setTimeout(() => {
            if (!connected) {
              conn.end();
              res.statusCode = 504;
              res.end(JSON.stringify({
                success: false,
                output: 'Connection timeout to test-ssh',
                exitCode: -1
              }));
            }
          }, 15000);

          // Clean up timeout on success/error
          res.on('finish', () => {
            clearTimeout(timeout);
          });
        } catch (error: any) {
          res.statusCode = 400;
          res.end(JSON.stringify({
            error: 'Invalid JSON',
            details: error.message
          }));
        }
      });
    });
  }
};

export default defineConfig({
  plugins: [validationApiPlugin, react()],
  server: {
    port: 3000,
    proxy: {
      '/guacamole': {
        target: 'http://guacamole:8080',
        changeOrigin: true,
        ws: true,
      },
    },
  },
});

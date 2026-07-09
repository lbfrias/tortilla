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
        // Track response state to prevent multiple responses (race condition fix)
        let responseSent = false;
        let timeoutId: ReturnType<typeof setTimeout>;

        const sendResponse = (statusCode: number, body: object) => {
          if (responseSent) return;
          responseSent = true;
          clearTimeout(timeoutId);
          res.statusCode = statusCode;
          res.end(JSON.stringify(body));
        };

        try {
          const { command } = JSON.parse(body);

          if (!command) {
            sendResponse(400, { error: 'Command is required' });
            return;
          }

          // SSH to test-ssh container
          const conn = new Client();
          let output = '';

          conn.on('ready', () => {
            conn.exec(command, (err: Error | null, stream: any) => {
              if (err) {
                sendResponse(500, {
                  success: false,
                  output: err.message,
                  exitCode: -1
                });
                conn.end();
                return;
              }

              stream.on('close', (code: number) => {
                sendResponse(200, {
                  success: code === 0,
                  output: output.trim(),
                  exitCode: code
                });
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

          // Handle connection errors (SSH leak fix - ensure conn.end() is called)
          conn.on('error', (err: Error) => {
            sendResponse(500, {
              success: false,
              output: err.message,
              exitCode: -1
            });
            conn.end();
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

          // Handle timeout (cleared via sendResponse to prevent firing after success)
          timeoutId = setTimeout(() => {
            sendResponse(504, {
              success: false,
              output: 'Connection timeout to test-ssh',
              exitCode: -1
            });
            conn.end();
          }, 15000);
        } catch (error: any) {
          sendResponse(400, {
            error: 'Invalid JSON',
            details: error.message
          });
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

import os from 'node:os';

const wildcard = new Set(['', '0.0.0.0', '::', '[::]']);

try {
  let bindAddress = process.env.DSH_BIND_ADDRESS || 'auto';
  if (bindAddress === 'auto') {
    const interfaces = Object.values(os.networkInterfaces()).flat();
    const match = interfaces.find(
      (entry) => entry && entry.family === 'IPv4' && !entry.internal,
    );
    bindAddress = match?.address || '';
  }
  if (wildcard.has(bindAddress)) {
    throw new Error('no concrete non-wildcard bind address is available');
  }

  const host = bindAddress.includes(':') && !bindAddress.startsWith('[')
    ? `[${bindAddress}]`
    : bindAddress;
  const port = process.env.DSH_PORT || '3080';
  const response = await fetch(`http://${host}:${port}/`, {
    redirect: 'manual',
    signal: AbortSignal.timeout(5000),
  });
  await response.body?.cancel();

  // DSH authenticates the root. 401 is the expected healthy status without a
  // session; 2xx/3xx are also accepted for a session-aware probe.
  if (response.status === 401 || (response.status >= 200 && response.status < 400)) {
    process.exit(0);
  }
  console.error(`dsh-healthcheck: unexpected HTTP ${response.status}`);
  process.exit(1);
} catch (error) {
  console.error(`dsh-healthcheck: ${error instanceof Error ? error.message : String(error)}`);
  process.exit(1);
}

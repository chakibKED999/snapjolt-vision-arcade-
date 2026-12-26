// Ask the CLI to flush emulator data and terminate its JVM on Windows, too.
// The parent owns this stdin pipe. An EOF also covers an unexpected parent exit.
const stop = () => {
  if (process.listenerCount('SIGINT')) process.emit('SIGINT');
  else process.exit(1);
};
process.stdin.resume();
process.stdin.once('end', stop);

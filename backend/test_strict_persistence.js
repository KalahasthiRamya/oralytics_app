// Test strict production persistence enforcement
const http = require('http');

async function testStrictPersistence() {
  console.log('--- TESTING STRICT PRODUCTION PERSISTENCE ENFORCEMENT ---');

  // Request to server which is currently operating with LocalFileDB fallback
  const res = await fetch('http://127.0.0.1:3000/api/health');
  const healthData = await res.json();
  console.log('Health check status code:', res.status);
  console.log('Database connection state:', healthData.database?.status);
  console.log('Storage engine declared:', healthData.database?.storageEngine);
  console.log('Degraded mode declared:', healthData.database?.degradedMode);

  // Verify headers
  console.log('X-Storage-Engine header:', res.headers.get('x-storage-engine'));
  console.log('X-Database-Connected header:', res.headers.get('x-database-connected'));

  if (res.headers.get('x-database-connected') === 'false' && healthData.database?.degradedMode === true) {
    console.log('SUCCESS: Server transparently reports degraded mode and offline MongoDB Atlas state.');
  } else {
    console.log('FAILURE: Server failed to report degraded mode accurately.');
  }
}

testStrictPersistence();

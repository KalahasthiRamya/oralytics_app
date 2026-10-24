require('dotenv').config();
const mongoose = require('mongoose');
const User = require('./models/User');
const WaterTracking = require('./models/WaterTracking');

async function testAtlasWritesAndPersistence() {
  console.log('=== TESTING REAL MONGODB ATLAS WRITES & PERSISTENCE ===');
  
  if (mongoose.connection.readyState !== 1) {
    console.log('Connecting to MongoDB Atlas...');
    await mongoose.connect(process.env.MONGODB_URI, { serverSelectionTimeoutMS: 8000 });
  }

  console.log(`[CONNECTED] Host: ${mongoose.connection.host}, DB Name: ${mongoose.connection.name}`);

  const testEmail = `atlas_test_${Date.now()}@oralytics.prod`;
  const testPhone = `+1555${Math.floor(1000000 + Math.random() * 9000000)}`;

  // 1. Real Write: Insert User
  console.log(`[WRITE] Creating user document: ${testEmail}...`);
  const user = await User.create({
    name: 'Atlas Verification User',
    email: testEmail,
    phone: testPhone,
    password: 'secure_hashed_password_test',
    age: '29',
    gender: 'Non-binary',
    isEmailVerified: true,
  });

  console.log(`[SUCCESS] User created with _id: ${user._id}`);

  // 2. Real Write: Insert Habit Log
  console.log(`[WRITE] Logging water intake for user ${user._id}...`);
  const waterLog = await WaterTracking.create({
    userId: user._id.toString(),
    liters: 0.75,
    glassCount: 3,
    loggedAt: new Date(),
  });
  console.log(`[SUCCESS] Water log created with _id: ${waterLog._id}`);

  // 3. Read Verification: Query directly from Atlas
  console.log(`[READ] Querying back user from Atlas cluster...`);
  const fetchedUser = await User.findById(user._id);
  if (!fetchedUser || fetchedUser.email !== testEmail) {
    throw new Error('User document verification failed on read!');
  }
  console.log(`[VERIFIED] Successfully fetched user: ${fetchedUser.name} (${fetchedUser.email})`);

  const fetchedWater = await WaterTracking.findOne({ userId: user._id.toString() });
  if (!fetchedWater || fetchedWater.liters !== 0.75) {
    throw new Error('Water log document verification failed on read!');
  }
  console.log(`[VERIFIED] Successfully fetched water log: ${fetchedWater.liters}L`);

  // 4. Clean up test records (non-destructive release testing)
  console.log(`[CLEANUP] Cleaning up test records...`);
  await WaterTracking.deleteOne({ _id: waterLog._id });
  await User.deleteOne({ _id: user._id });
  console.log(`[CLEANUP] Test records cleaned successfully.`);

  console.log('=== MONGODB ATLAS PERSISTENCE & WRITES FULLY VERIFIED ===');
  await mongoose.disconnect();
}

testAtlasWritesAndPersistence().catch(err => {
  console.error('[FAILED] Atlas verification error:', err.message);
  process.exit(1);
});

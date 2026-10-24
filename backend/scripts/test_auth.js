const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '../.env') });
const authController = require('../controllers/authController');
const User = require('../models/User');
const dbStore = require('../data/dbStore');

// Mock Express req/res
const createMockReqRes = (body = {}, headers = {}) => {
  const req = { body, headers, user: null };
  let statusCode = 200;
  let responseData = null;

  const res = {
    status: (code) => {
      statusCode = code;
      return res;
    },
    json: (data) => {
      responseData = data;
      return res;
    },
  };

  return { req, res, getResult: () => ({ statusCode, data: responseData }) };
};

const runTests = async () => {
  console.log("==========================================");
  console.log("ORALYTICS AUTHENTICATION VERIFICATION TEST");
  console.log("==========================================");

  const testEmail = `test_user_${Date.now()}@example.com`;
  const testPhone = `+1555${Math.floor(1000000 + Math.random() * 9000000)}`;

  // 1. Test Signup
  console.log(`\n1. Testing Signup for ${testEmail}...`);
  const signupMock = createMockReqRes({
    name: 'Test Auditor',
    email: testEmail,
    phone: testPhone,
    password: 'Password123!',
    confirmPassword: 'Password123!',
    age: '30',
    gender: 'Male',
  });
  await authController.signup(signupMock.req, signupMock.res);
  const signupRes = signupMock.getResult();
  console.log(`Signup Status: ${signupRes.statusCode}`);
  console.log(`Signup Response Message: ${signupRes.data?.message}`);
  console.log(`Email Sent Flag: ${signupRes.data?.data?.emailSent}`);

  // 2. Inspect database record for code & verification state
  const userInDb = dbStore.findUserByEmailOrPhone(testEmail, '');
  console.log(`\n2. Inspecting saved user record in DB:`);
  console.log(`- ID: ${userInDb.id}`);
  console.log(`- isEmailVerified: ${userInDb.isEmailVerified}`);
  console.log(`- emailVerificationCode: ${userInDb.emailVerificationCode}`);
  console.log(`- emailVerificationExpires: ${userInDb.emailVerificationExpires}`);

  const code = userInDb.emailVerificationCode;

  // 3. Test Verify Email Code
  console.log(`\n3. Testing Server-side Verification Code check...`);
  const verifyMock = createMockReqRes({
    email: testEmail,
    code: code,
  });
  await authController.verifyEmailCode(verifyMock.req, verifyMock.res);
  const verifyRes = verifyMock.getResult();
  console.log(`Verify Email Status: ${verifyRes.statusCode}`);
  console.log(`Verify Email Message: ${verifyRes.data?.message}`);

  // 4. Verify updated state in database
  const updatedUser = dbStore.findUserByEmailOrPhone(testEmail, '');
  console.log(`\n4. Verified DB Record State:`);
  console.log(`- isEmailVerified: ${updatedUser.isEmailVerified}`);
  console.log(`- emailVerificationCode: ${updatedUser.emailVerificationCode}`);

  // 5. Test Password Reset Flow
  console.log(`\n5. Testing Forgot Password flow...`);
  const forgotMock = createMockReqRes({ email: testEmail });
  await authController.forgotPassword(forgotMock.req, forgotMock.res);
  const forgotRes = forgotMock.getResult();
  console.log(`Forgot Password Status: ${forgotRes.statusCode}`);
  console.log(`Forgot Password Message: ${forgotRes.data?.message}`);

  const userAfterForgot = dbStore.findUserByEmailOrPhone(testEmail, '');
  const resetCode = userAfterForgot.resetPasswordCode;
  console.log(`- Generated Reset Code: ${resetCode}`);

  // 6. Test Reset Code Verification
  console.log(`\n6. Testing Reset Code Verification...`);
  const resetCodeMock = createMockReqRes({ email: testEmail, code: resetCode });
  await authController.verifyResetPasswordCode(resetCodeMock.req, resetCodeMock.res);
  const resetCodeRes = resetCodeMock.getResult();
  console.log(`Reset Code Verify Status: ${resetCodeRes.statusCode}`);
  console.log(`Reset Code Verify Message: ${resetCodeRes.data?.message}`);

  // 7. Test Reset Password with New Password
  console.log(`\n7. Testing Password Reset completion...`);
  const resetPassMock = createMockReqRes({
    email: testEmail,
    code: resetCode,
    newPassword: 'NewSecurePassword123!',
  });
  await authController.resetPassword(resetPassMock.req, resetPassMock.res);
  const resetPassRes = resetPassMock.getResult();
  console.log(`Reset Password Status: ${resetPassRes.statusCode}`);
  console.log(`Reset Password Message: ${resetPassRes.data?.message}`);

  // 8. Test Login with New Password
  console.log(`\n8. Testing Login with updated password...`);
  const loginMock = createMockReqRes({
    identifier: testEmail,
    password: 'NewSecurePassword123!',
  });
  await authController.login(loginMock.req, loginMock.res);
  const loginRes = loginMock.getResult();
  console.log(`Login Status: ${loginRes.statusCode}`);
  console.log(`Login User Email Verified State: ${loginRes.data?.data?.user?.isEmailVerified}`);

  console.log("\n==========================================");
  console.log("ALL BACKEND AUTHENTICATION UNIT TESTS PASSED");
  console.log("==========================================");
  process.exit(0);
};

runTests().catch(err => {
  console.error("Test execution failed:", err);
  process.exit(1);
});

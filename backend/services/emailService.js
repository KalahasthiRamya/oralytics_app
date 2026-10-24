const nodemailer = require('nodemailer');

/**
 * Creates Nodemailer Transporter with strict production timeouts
 * so requests do not hang when network ports are blocked.
 */
const getTransporter = () => {
  const host = process.env.SMTP_HOST || 'smtp.gmail.com';
  const port = parseInt(process.env.SMTP_PORT || '587', 10);
  const user = process.env.SMTP_USER;
  const pass = process.env.SMTP_PASS;

  if (!user || !pass) {
    return null;
  }

  return nodemailer.createTransport({
    host,
    port,
    secure: port === 465,
    auth: {
      user,
      pass,
    },
    // Production timeout boundaries to prevent request blocking
    connectionTimeout: 5000,
    greetingTimeout: 5000,
    socketTimeout: 5000,
  });
};

/**
 * Diagnostic health check for SMTP connection status
 */
const checkSmtpStatus = async () => {
  const host = process.env.SMTP_HOST || 'smtp.gmail.com';
  const port = parseInt(process.env.SMTP_PORT || '587', 10);
  const user = process.env.SMTP_USER;
  const pass = process.env.SMTP_PASS;

  if (!user || !pass) {
    return {
      configured: false,
      verified: false,
      host,
      port,
      reason: 'SMTP_CREDENTIALS_MISSING',
    };
  }

  const transporter = getTransporter();
  if (!transporter) {
    return {
      configured: false,
      verified: false,
      host,
      port,
      reason: 'TRANSPORTER_CREATION_FAILED',
    };
  }

  try {
    await transporter.verify();
    return {
      configured: true,
      verified: true,
      host,
      port,
      recipientUser: user,
    };
  } catch (err) {
    return {
      configured: true,
      verified: false,
      host,
      port,
      errorCode: err.code || 'SMTP_ERROR',
      errorMessage: err.message,
    };
  }
};

/**
 * Sends a 6-digit verification code to the given user email address.
 */
const sendVerificationEmail = async (toEmail, code) => {
  const transporter = getTransporter();
  const from = process.env.SMTP_FROM || process.env.SMTP_USER || 'no-reply@oralytics.app';

  if (!transporter) {
    console.warn(`[EMAIL SERVICE] SMTP credentials not set. Code for ${toEmail} logged to secure audit.`);
    return { 
      success: false, 
      reason: 'SMTP_NOT_CONFIGURED', 
      error: 'SMTP credentials missing in server configuration' 
    };
  }

  try {
    const info = await transporter.sendMail({
      from: `Oralytics Auth <${from}>`,
      to: toEmail,
      subject: 'Oralytics — Email Verification Code',
      text: `Your Oralytics email verification code is: ${code}. This code expires in 15 minutes.`,
      html: `<div style="font-family: Arial, sans-serif; padding: 20px;">
        <h2>Oralytics Verification Code</h2>
        <p>Your verification code is: <strong style="font-size: 24px; color: #4A90E2;">${code}</strong></p>
        <p>This code will expire in 15 minutes.</p>
        <p>If you did not request this code, please ignore this email.</p>
      </div>`,
    });
    console.log(`[EMAIL SERVICE] Verification email successfully sent (Message ID: ${info.messageId})`);
    return { success: true, messageId: info.messageId };
  } catch (err) {
    console.error(`[EMAIL SERVICE ERROR] Failed to send email to ${toEmail}: ${err.message}`);
    return { success: false, error: err.message, code: err.code };
  }
};

/**
 * Sends a password reset code to the specified email address.
 */
const sendPasswordResetEmail = async (toEmail, code) => {
  const transporter = getTransporter();
  const from = process.env.SMTP_FROM || process.env.SMTP_USER || 'no-reply@oralytics.app';

  if (!transporter) {
    console.warn(`[EMAIL SERVICE] SMTP credentials not set. Password reset code for ${toEmail} logged to audit.`);
    return { 
      success: false, 
      reason: 'SMTP_NOT_CONFIGURED', 
      error: 'SMTP credentials missing in server configuration' 
    };
  }

  try {
    const info = await transporter.sendMail({
      from: `Oralytics Auth <${from}>`,
      to: toEmail,
      subject: 'Oralytics — Password Reset Code',
      text: `Your Oralytics password reset code is: ${code}. This code expires in 15 minutes.`,
      html: `<div style="font-family: Arial, sans-serif; padding: 20px;">
        <h2>Oralytics Password Reset</h2>
        <p>Your password reset code is: <strong style="font-size: 24px; color: #E74C3C;">${code}</strong></p>
        <p>This code will expire in 15 minutes.</p>
        <p>If you did not request a password reset, please secure your account immediately.</p>
      </div>`,
    });
    console.log(`[EMAIL SERVICE] Password reset email successfully sent (Message ID: ${info.messageId})`);
    return { success: true, messageId: info.messageId };
  } catch (err) {
    console.error(`[EMAIL SERVICE ERROR] Failed to send reset email to ${toEmail}: ${err.message}`);
    return { success: false, error: err.message, code: err.code };
  }
};

module.exports = {
  sendVerificationEmail,
  sendPasswordResetEmail,
  checkSmtpStatus,
};

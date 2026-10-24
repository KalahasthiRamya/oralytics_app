const swaggerUi = require('swagger-ui-express');

const swaggerDocument = {
  openapi: '3.0.0',
  info: {
    title: 'Oralytics Healthcare REST API',
    version: '1.0.0',
    description: 'Complete Backend REST API Documentation for Oralytics Mobile App (Habit Recovery & AI Oral Health Analysis)',
  },
  servers: [
    { url: 'http://localhost:3000/api', description: 'Local Development Server' },
  ],
  paths: {
    '/auth/signup': {
      post: {
        summary: 'Register new user account',
        responses: { '201': { description: 'Account created successfully' } },
      },
    },
    '/auth/login': {
      post: {
        summary: 'Authenticate user & issue JWT token',
        responses: { '200': { description: 'Login successful' }, '401': { description: 'Invalid credentials' } },
      },
    },
    '/user/profile': {
      get: { summary: 'Get user profile details', responses: { '200': { description: 'User profile object' } } },
      put: { summary: 'Update user profile details', responses: { '200': { description: 'Updated profile object' } } },
    },
    '/assessment/submit': {
      post: { summary: 'Submit health assessment questionnaire', responses: { '201': { description: 'Assessment saved & AI score calculated' } } },
    },
    '/ai/analysis': {
      get: { summary: 'Get AI oral health risk breakdown & recommendations', responses: { '200': { description: 'AI Risk analysis report' } } },
    },
    '/tracking/smoking': {
      post: { summary: 'Log daily cigarette consumption & trigger', responses: { '200': { description: 'Logged successfully' } } },
    },
    '/reports/export-pdf': {
      get: { summary: 'Export user health report as PDF document', responses: { '200': { description: 'PDF Binary stream' } } },
    },
  },
};

const setupSwagger = (app) => {
  app.use('/api-docs', swaggerUi.serve, swaggerUi.setup(swaggerDocument));
  console.log('Swagger API Documentation available at http://localhost:3000/api-docs');
};

module.exports = setupSwagger;

const fs = require('fs');
const path = require('path');

const DB_FILE = path.join(__dirname, 'dbStore.json');

const initialData = {
  users: [
    {
      id: 'user_demo_alex',
      name: 'Alex Johnson',
      email: 'alex.johnson@oralytics.app',
      phone: '+1 (555) 234-5678',
      password: '$2a$10$YourHashedPasswordHere1234567890',
      rawPassword: 'password123',
      age: '28',
      gender: 'Non-binary',
      oralHealthScore: 78,
    }
  ],
  assessments: [],
  habitLogs: [],
  notifications: [],
  aiChats: [],
};

class LocalFileDB {
  constructor() {
    this.data = initialData;
    this.load();
  }

  load() {
    try {
      if (fs.existsSync(DB_FILE)) {
        const raw = fs.readFileSync(DB_FILE, 'utf8');
        this.data = JSON.parse(raw);
        if (!this.data.aiChats) this.data.aiChats = [];
      } else {
        this.save();
      }
    } catch (e) {
      console.error('Error loading DB file:', e);
    }
  }

  save() {
    try {
      const dir = path.dirname(DB_FILE);
      if (!fs.existsSync(dir)) {
        fs.mkdirSync(dir, { recursive: true });
      }
      fs.writeFileSync(DB_FILE, JSON.stringify(this.data, null, 2), 'utf8');
    } catch (e) {
      console.error('Error saving DB file:', e);
    }
  }

  getUsers() {
    return this.data.users || [];
  }

  getUserById(id) {
    return (this.data.users || []).find(u => u.id === id);
  }

  findUserByFirebaseUid(firebaseUid) {
    const normUid = firebaseUid ? String(firebaseUid).trim() : '';
    if (!normUid) return undefined;
    return (this.data.users || []).find(u => u.firebaseUid && u.firebaseUid === normUid);
  }

  findUserByEmailOrPhone(email, phone) {
    const normEmail = email ? email.trim().toLowerCase() : '';
    const normPhone = phone ? phone.trim().replaceAll(' ', '') : '';
    return (this.data.users || []).find(u => 
      (normEmail && u.email && u.email.toLowerCase() === normEmail) ||
      (normPhone && u.phone && u.phone.replaceAll(' ', '') === normPhone)
    );
  }

  saveUser(user) {
    const idx = (this.data.users || []).findIndex(u =>
      u.id === user.id ||
      (user.firebaseUid && u.firebaseUid && u.firebaseUid === user.firebaseUid) ||
      (user.email && u.email && u.email.toLowerCase() === user.email.toLowerCase())
    );
    if (idx >= 0) {
      this.data.users[idx] = { ...this.data.users[idx], ...user };
    } else {
      this.data.users.push(user);
    }
    this.save();
    return user;
  }

  deleteUser(userId) {
    this.data.users = (this.data.users || []).filter(u => u.id !== userId && u._id !== userId);
    this.data.habitLogs = (this.data.habitLogs || []).filter(h => h.userId !== userId);
    this.data.assessments = (this.data.assessments || []).filter(a => a.userId !== userId);
    this.data.aiChats = (this.data.aiChats || []).filter(c => c.userId !== userId);
    this.save();
  }

  getHabitsByUserId(userId) {
    return (this.data.habitLogs || []).filter(h => h.userId === userId);
  }

  saveHabit(habitLog) {
    const entry = {
      id: 'habit_' + Date.now() + '_' + Math.floor(Math.random() * 1000),
      createdAt: new Date().toISOString(),
      ...habitLog,
    };
    if (!this.data.habitLogs) this.data.habitLogs = [];
    this.data.habitLogs.push(entry);
    this.save();
    return entry;
  }

  getAssessmentsByUserId(userId) {
    return (this.data.assessments || []).filter(a => a.userId === userId);
  }

  getAssessmentByUserId(userId) {
    const list = this.getAssessmentsByUserId(userId);
    return list.length > 0 ? list[list.length - 1] : null;
  }

  saveAssessment(assessment) {
    const entry = {
      id: 'assessment_' + Date.now(),
      createdAt: new Date().toISOString(),
      ...assessment,
    };
    if (!this.data.assessments) this.data.assessments = [];
    this.data.assessments.push(entry);
    this.save();
    return entry;
  }

  saveAIChat(chatLog) {
    const entry = {
      id: 'ai_chat_' + Date.now(),
      createdAt: new Date().toISOString(),
      ...chatLog,
    };
    if (!this.data.aiChats) this.data.aiChats = [];
    this.data.aiChats.push(entry);
    this.save();
    return entry;
  }

  getAIChatsByUserId(userId) {
    return (this.data.aiChats || []).filter(c => c.userId === userId);
  }
}

module.exports = new LocalFileDB();

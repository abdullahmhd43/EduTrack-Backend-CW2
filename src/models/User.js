const mongoose = require('mongoose');

const userSchema = new mongoose.Schema(
  {
    name: { type: String, required: true, trim: true, maxlength: 80 },
    email: { type: String, required: true, unique: true, lowercase: true, trim: true, index: true },
    passwordHash: { type: String, required: true, select: false },
    studentId: { type: String, trim: true, maxlength: 30, default: '' },
    program: { type: String, trim: true, maxlength: 100, default: '' },
    // Authorization is decided ONLY from this server-side field (never from the client or the JWT payload).
    role: { type: String, enum: ['student', 'lecturer', 'admin'], default: 'student', index: true },
    isActive: { type: Boolean, default: true }, // false = deactivated: cannot log in, existing tokens stop working
  },
  {
    timestamps: true,
    toJSON: {
      transform: (_doc, ret) => {
        ret.id = String(ret._id);
        delete ret._id;
        delete ret.__v;
        delete ret.passwordHash;
        return ret;
      },
    },
  }
);

module.exports = mongoose.model('User', userSchema);

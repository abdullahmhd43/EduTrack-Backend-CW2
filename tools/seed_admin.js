/**
 * Creates (or promotes) the FIRST administrator. There is no public admin registration.
 *
 *   1. put ADMIN_EMAIL and ADMIN_PASSWORD (and optionally ADMIN_NAME) in backend/.env  (never commit .env)
 *   2. npm run seed:admin
 *   3. remove ADMIN_PASSWORD from .env afterwards
 *
 * - If the e-mail already exists the account is promoted to admin; its password is only replaced with --reset-password.
 * - The password is read from the environment only and is never printed or stored in plain text (bcrypt hash).
 */
require('dotenv').config();
const bcrypt = require('bcryptjs');
const mongoose = require('mongoose');
const { z } = require('zod');
const { env } = require('../src/config/env');
const User = require('../src/models/User');

const schema = z.object({
  ADMIN_EMAIL: z.string().trim().toLowerCase().email(),
  ADMIN_PASSWORD: z.string().min(10, 'at least 10 characters').regex(/[A-Za-z]/, 'needs a letter').regex(/\d/, 'needs a number'),
  ADMIN_NAME: z.string().trim().min(2).max(80).default('System Administrator'),
});

async function main() {
  const parsed = schema.safeParse(process.env);
  if (!parsed.success) {
    console.error('Cannot seed admin. Check ADMIN_EMAIL / ADMIN_PASSWORD in .env:');
    parsed.error.issues.forEach((i) => console.error(` - ${i.path.join('.')}: ${i.message}`));
    process.exit(1);
  }
  if (!env.mongoUri) { console.error('MONGODB_URI is missing in .env'); process.exit(1); }
  const { ADMIN_EMAIL: email, ADMIN_PASSWORD: pw, ADMIN_NAME: name } = parsed.data;
  const resetPassword = process.argv.includes('--reset-password');

  await mongoose.connect(env.mongoUri);
  const existing = await User.findOne({ email }).select('+passwordHash');
  if (existing) {
    existing.role = 'admin';
    existing.isActive = true;
    if (resetPassword) existing.passwordHash = await bcrypt.hash(pw, 12);
    await existing.save();
    console.log(`Existing account ${email} is now an admin${resetPassword ? ' (password reset)' : ''}.`);
  } else {
    await User.create({ name, email, passwordHash: await bcrypt.hash(pw, 12), role: 'admin' });
    console.log(`Admin account created for ${email}.`);
  }
  console.log('Now remove ADMIN_PASSWORD from your .env file.');
  await mongoose.disconnect();
}

main().catch(async (err) => { console.error('Seed failed:', err.message); await mongoose.disconnect().catch(() => {}); process.exit(1); });

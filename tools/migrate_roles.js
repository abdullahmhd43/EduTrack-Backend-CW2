/**
 * Safe, additive migration for databases created BEFORE roles existed.
 *   node tools/migrate_roles.js            -> dry run: only prints how many users would change
 *   node tools/migrate_roles.js --apply    -> sets role="student" and isActive=true where missing
 * It never deletes or overwrites existing values and is safe to run more than once.
 * (The app also treats a missing role as "student", so running it is recommended but not required.)
 */
require('dotenv').config();
const mongoose = require('mongoose');
const { env } = require('../src/config/env');

async function main() {
  if (!env.mongoUri) { console.error('MONGODB_URI is missing in .env'); process.exit(1); }
  const apply = process.argv.includes('--apply');
  await mongoose.connect(env.mongoUri);
  const users = mongoose.connection.collection('users');
  const noRole = await users.countDocuments({ role: { $exists: false } });
  const noActive = await users.countDocuments({ isActive: { $exists: false } });
  console.log(`Users without role: ${noRole}, without isActive: ${noActive}`);
  if (apply) {
    const a = await users.updateMany({ role: { $exists: false } }, { $set: { role: 'student' } });
    const b = await users.updateMany({ isActive: { $exists: false } }, { $set: { isActive: true } });
    console.log(`Updated role on ${a.modifiedCount} user(s), isActive on ${b.modifiedCount} user(s).`);
  } else {
    console.log('Dry run only. Re-run with --apply to write the changes.');
  }
  await mongoose.disconnect();
}
main().catch(async (e) => { console.error('Migration failed:', e.message); await mongoose.disconnect().catch(() => {}); process.exit(1); });

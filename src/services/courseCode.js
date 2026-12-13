const crypto = require('crypto');
const OfficialCourse = require('../models/OfficialCourse');

// No 0/O/1/I so a code can be read aloud or typed from a slide without mistakes.
const ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const make = () => Array.from({ length: 6 }, () => ALPHABET[crypto.randomInt(ALPHABET.length)]).join('');

async function uniqueJoinCode() {
  for (let i = 0; i < 10; i += 1) {
    const code = make();
    // eslint-disable-next-line no-await-in-loop
    if (!(await OfficialCourse.exists({ joinCode: code }))) return code;
  }
  throw new Error('Could not generate a unique join code');
}

module.exports = { uniqueJoinCode };

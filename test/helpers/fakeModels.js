/**
 * Tiny in-memory stand-in for the Mongoose models, used ONLY by the "logic" tests
 * (test/unit/roles.logic.test.js). It runs the REAL routes, middleware, controllers and services against
 * plain arrays, so authorization, validation and business rules are exercised without a database.
 *
 * It implements just the subset of the Mongoose API the services use. It does NOT prove MongoDB-specific
 * behaviour (real unique indexes, casting, populate): that is what test/integration/*.test.js is for
 * (needs TEST_MONGODB_URI).
 */
const path = require('path');
const mongoose = require('mongoose');

const isOid = (v) => v instanceof mongoose.Types.ObjectId;
const norm = (v) => {
  if (v === undefined || v === null) return null;
  if (v instanceof Date) return v.getTime();
  if (isOid(v)) return String(v);
  return v;
};
const isOpObject = (c) => c && typeof c === 'object' && !(c instanceof RegExp) && !(c instanceof Date) && !isOid(c) && !Array.isArray(c)
  && Object.keys(c).length > 0 && Object.keys(c).every((k) => k.startsWith('$'));

function matches(rec, filter = {}) {
  return Object.entries(filter).every(([key, cond]) => {
    if (key === '$or') return cond.some((f) => matches(rec, f));
    const v = rec[key];
    if (cond instanceof RegExp) return typeof v === 'string' && cond.test(v);
    if (isOpObject(cond)) {
      return Object.entries(cond).every(([op, arg]) => {
        const nv = norm(v);
        switch (op) {
          case '$in': return arg.map(norm).includes(nv);
          case '$nin': return !arg.map(norm).includes(nv);
          case '$ne': return nv !== norm(arg);
          case '$gte': return nv !== null && nv >= norm(arg);
          case '$gt': return nv !== null && nv > norm(arg);
          case '$lte': return nv !== null && nv <= norm(arg);
          case '$lt': return nv !== null && nv < norm(arg);
          default: throw new Error(`fakeModels: unsupported operator ${op}`);
        }
      });
    }
    return norm(v) === norm(cond);
  });
}

function make(name, { defaults = {}, unique = [], hide = [] } = {}) {
  let store = [];
  const clone = (r) => ({ ...r });

  class Query {
    constructor(filter) { this.filter = filter; this._sort = null; this._skip = 0; this._limit = Infinity; }
    sort(s) { this._sort = s; return this; }
    skip(n) { this._skip = n; return this; }
    limit(n) { this._limit = n; return this; }
    select() { return this; }
    lean() { return this; }
    exec() {
      let rows = store.filter((r) => matches(r, this.filter));
      if (this._sort) {
        const [[f, dir]] = Object.entries(this._sort);
        rows = rows.slice().sort((a, b) => {
          const x = norm(a[f]); const y = norm(b[f]);
          if (x === y) return 0;
          return (x > y ? 1 : -1) * dir;
        });
      }
      return Promise.resolve(rows.slice(this._skip, this._skip + this._limit).map((r) => new Model(clone(r), true)));
    }
    then(res, rej) { return this.exec().then(res, rej); }
  }

  class Model {
    constructor(data, loaded = false) {
      Object.assign(this, loaded ? data : { ...Object.fromEntries(Object.entries(defaults).map(([k, v]) => [k, typeof v === 'function' ? v() : v])), ...data });
      if (!this._id) this._id = new mongoose.Types.ObjectId();
    }

    async save() {
      const now = new Date();
      const rec = { ...this };
      const idx = store.findIndex((r) => String(r._id) === String(this._id));
      unique.forEach((fields) => {
        const clash = store.find((r) => String(r._id) !== String(this._id) && fields.every((f) => norm(r[f]) === norm(rec[f])));
        if (clash) { const e = new Error(`E11000 duplicate key (${name}: ${fields.join('+')})`); e.code = 11000; throw e; }
      });
      if (idx === -1) { rec.createdAt = this.createdAt || now; rec.updatedAt = now; store.push(rec); } else { rec.updatedAt = now; store[idx] = rec; }
      this.createdAt = rec.createdAt; this.updatedAt = rec.updatedAt;
      return this;
    }

    async deleteOne() { store = store.filter((r) => String(r._id) !== String(this._id)); }

    toJSON() {
      const o = { ...this, id: String(this._id) };
      delete o._id; delete o.__v;
      hide.forEach((h) => delete o[h]);
      return o;
    }

    static async create(data) { const d = new Model(data); await d.save(); return d; }
    static find(filter) { return new Query(filter); }
    static findOne(filter) { return { select() { return this; }, then: (res, rej) => new Query(filter).limit(1).exec().then((a) => a[0] || null).then(res, rej) }; }
    static findById(id) { return Model.findOne({ _id: id }); }
    static async countDocuments(filter = {}) { return store.filter((r) => matches(r, filter)).length; }
    static async exists(filter) { const r = store.find((x) => matches(x, filter)); return r ? { _id: r._id } : null; }
    static async distinct(field, filter = {}) { return [...new Map(store.filter((r) => matches(r, filter)).map((r) => [String(r[field]), r[field]])).values()]; }
    static async updateMany(filter, update) { store.forEach((r) => { if (matches(r, filter)) Object.assign(r, update.$set || {}); }); }
    static async deleteMany(filter = {}) { store = store.filter((r) => !matches(r, filter)); }
    static _reset() { store = []; }
    static _all() { return store.map(clone); }
  }
  Object.defineProperty(Model, 'modelName', { value: name });
  return Model;
}

const SPECS = {
  User: { defaults: { role: 'student', isActive: true, studentId: '', program: '' }, unique: [['email']], hide: ['passwordHash'] },
  OfficialCourse: { defaults: { description: '', lecturerId: null }, unique: [['code'], ['joinCode']] },
  Enrollment: { unique: [['courseId', 'studentId']] },
  ClassAssignment: { defaults: { maxMarks: 100, description: '' } },
  Submission: { defaults: { status: 'submitted', marks: null, feedback: '', gradedBy: null, gradedAt: null }, unique: [['assignmentId', 'studentId']] },
  Announcement: {},
  AuditLog: {},
  Course: {}, Assignment: {}, StudySession: {}, Note: {}, Event: {},
};

/** Call BEFORE requiring src/app. Replaces every model module with a fake. */
function install(jestObj) {
  const models = {};
  Object.entries(SPECS).forEach(([name, spec]) => {
    models[name] = make(name, spec);
    jestObj.doMock(path.join(__dirname, '..', '..', 'src', 'models', name), () => models[name]);
  });
  return models;
}

module.exports = { install, make };

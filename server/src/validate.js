const { ApiError } = require('./errors');

const CATEGORIES = ['Gaming', 'Cameras', 'Watches', 'Collectibles', 'Other'];
const MAX_PRICE = 10_000_000;

function text(body, field, min, max) {
  const value = typeof body?.[field] === 'string' ? body[field].trim() : '';
  if (value.length < min || value.length > max) {
    throw new ApiError(400, 'INVALID_INPUT', `${field} must be ${min} to ${max} characters`);
  }
  return value;
}

function rupees(body, field) {
  const value = body?.[field];
  if (!Number.isInteger(value) || value < 1 || value > MAX_PRICE) {
    throw new ApiError(400, 'INVALID_INPUT', `${field} must be a whole number of rupees from 1 to ${MAX_PRICE}`);
  }
  return value;
}

function id(value) {
  if (!/^[1-9]\d{0,8}$/.test(value)) throw new ApiError(404, 'NOT_FOUND', 'Item not found');
  return Number(value);
}

function registration(body) {
  const name = text(body, 'name', 2, 40);
  const email = text(body, 'email', 5, 120).toLowerCase();
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    throw new ApiError(400, 'INVALID_INPUT', 'Enter a valid email address');
  }
  const password = body.password;
  if (typeof password !== 'string' || password.length < 8 || password.length > 100) {
    throw new ApiError(400, 'INVALID_INPUT', 'password must be 8 to 100 characters');
  }
  return { name, email, password };
}

function newItem(body) {
  const category = body?.category;
  if (!CATEGORIES.includes(category)) {
    throw new ApiError(400, 'INVALID_INPUT', `category must be one of ${CATEGORIES.join(', ')}`);
  }
  const hours = body.durationHours;
  if (!Number.isInteger(hours) || hours < 1 || hours > 168) {
    throw new ApiError(400, 'INVALID_INPUT', 'durationHours must be 1 to 168');
  }
  return {
    title: text(body, 'title', 3, 80),
    description: text(body, 'description', 0, 1000),
    category,
    startPrice: rupees(body, 'startPrice'),
    minStep: rupees(body, 'minStep'),
    hours,
  };
}

module.exports = { CATEGORIES, text, rupees, id, registration, newItem };

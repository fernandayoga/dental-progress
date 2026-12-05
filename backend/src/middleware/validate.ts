import { Request, Response, NextFunction } from 'express';
import { sendError } from '../utils/response.js';

export const validateLogin = (
  req: Request,
  res: Response,
  next: NextFunction
): void => {
  const { email, password } = req.body;
  const errors: Record<string, string> = {};

  if (!email || typeof email !== 'string' || !email.trim()) {
    errors.email = 'Email address is required.';
  } else if (!/^\S+@\S+\.\S+$/.test(email.trim())) {
    errors.email = 'Please provide a valid email address.';
  }

  if (!password || typeof password !== 'string' || password.length === 0) {
    errors.password = 'Password is required.';
  }

  if (Object.keys(errors).length > 0) {
    sendError(res, 'Validation failed', 400, errors);
    return;
  }

  next();
};

export const validateRegister = (
  req: Request,
  res: Response,
  next: NextFunction
): void => {
  const { name, email, password } = req.body;
  const errors: Record<string, string> = {};

  if (!name || typeof name !== 'string' || name.trim().length < 2) {
    errors.name = 'Full name is required (minimum 2 characters).';
  }

  if (!email || typeof email !== 'string' || !email.trim()) {
    errors.email = 'Email address is required.';
  } else if (!/^\S+@\S+\.\S+$/.test(email.trim())) {
    errors.email = 'Please enter a valid email address.';
  }

  if (!password || typeof password !== 'string' || password.length < 6) {
    errors.password = 'Password must be at least 6 characters.';
  }

  if (Object.keys(errors).length > 0) {
    sendError(res, 'Validation failed', 400, errors);
    return;
  }

  next();
};

const PATIENT_NAME_REGEX = /^[a-zA-Z\s.'-]+$/;
const HAS_LETTER_REGEX = /[a-zA-Z]/;
const PHONE_ALLOWED_REGEX = /^\+?[0-9\s-]+$/;

function validatePatientNameField(name: unknown): string | null {
  if (!name || typeof name !== 'string' || name.trim().length === 0) {
    return 'Patient full name is required.';
  }
  const trimmed = name.trim();
  if (trimmed.length < 2 || trimmed.length > 100) {
    return 'Patient full name must be between 2 and 100 characters.';
  }
  if (!PATIENT_NAME_REGEX.test(trimmed) || !HAS_LETTER_REGEX.test(trimmed)) {
    return 'Full name can only contain letters (no numbers or symbols).';
  }
  return null;
}

function validatePhoneField(phone: unknown): string | null {
  if (!phone || typeof phone !== 'string' || phone.trim().length === 0) {
    return 'Phone number is required.';
  }
  const trimmed = phone.trim();
  if (!PHONE_ALLOWED_REGEX.test(trimmed)) {
    return 'Phone number can only contain digits (0-9).';
  }
  const digitsOnly = trimmed.replace(/[^0-9]/g, '');
  if (digitsOnly.length < 10 || digitsOnly.length > 15) {
    return 'Phone number must be between 10 and 15 digits.';
  }
  return null;
}

export const validatePatient = (
  req: Request,
  res: Response,
  next: NextFunction
): void => {
  const { name, dateOfBirth, gender, phone } = req.body;
  const errors: Record<string, string> = {};

  const nameErr = validatePatientNameField(name);
  if (nameErr) {
    errors.name = nameErr;
  }

  if (!dateOfBirth) {
    errors.dateOfBirth = 'Date of birth is required.';
  } else {
    const dob = new Date(dateOfBirth);
    if (isNaN(dob.getTime())) {
      errors.dateOfBirth = 'Invalid date of birth.';
    }
  }

  const validGenders = ['Male', 'Female', 'Other'];
  if (!gender || !validGenders.includes(gender)) {
    errors.gender = 'Gender must be one of: Male, Female, Other.';
  }

  const phoneErr = validatePhoneField(phone);
  if (phoneErr) {
    errors.phone = phoneErr;
  }

  if (Object.keys(errors).length > 0) {
    sendError(res, 'Validation failed', 400, errors);
    return;
  }

  next();
};

export const validatePatientUpdate = (
  req: Request,
  res: Response,
  next: NextFunction
): void => {
  const { name, dateOfBirth, gender, phone } = req.body;
  const errors: Record<string, string> = {};

  if (name !== undefined) {
    const nameErr = validatePatientNameField(name);
    if (nameErr) errors.name = nameErr;
  }

  if (dateOfBirth !== undefined) {
    const dob = new Date(dateOfBirth);
    if (isNaN(dob.getTime())) {
      errors.dateOfBirth = 'Invalid date of birth.';
    }
  }

  if (gender !== undefined) {
    const validGenders = ['Male', 'Female', 'Other'];
    if (!validGenders.includes(gender)) {
      errors.gender = 'Gender must be one of: Male, Female, Other.';
    }
  }

  if (phone !== undefined) {
    const phoneErr = validatePhoneField(phone);
    if (phoneErr) errors.phone = phoneErr;
  }

  if (Object.keys(errors).length > 0) {
    sendError(res, 'Validation failed', 400, errors);
    return;
  }

  next();
};

export const validatePhotoUpload = (
  req: Request,
  res: Response,
  next: NextFunction
): void => {
  if (!req.file) {
    sendError(res, 'A dental photo file is required for upload.', 400);
    return;
  }
  next();
};

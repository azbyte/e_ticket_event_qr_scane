const { normalizeAttendeeFields } = require('./eventValidation');

const escapeCsvValue = (value) => {
  if (value === null || value === undefined) return '';
  let text = typeof value === 'string'
    ? value
    : typeof value === 'object'
      ? JSON.stringify(value)
      : String(value);
  if (/^[=+\-@\t\r]/.test(text)) text = `'${text}`;
  if (/[",\n\r]/.test(text)) text = `"${text.replace(/"/g, '""')}"`;
  return text;
};

const parseCustomFields = (value) => {
  if (value === null || value === undefined) return {};
  let parsed = value;
  if (typeof parsed === 'string') {
    try {
      parsed = JSON.parse(parsed);
    } catch (_error) {
      throw new Error('Data custom_fields peserta tidak valid');
    }
  }
  if (typeof parsed === 'object' && !Array.isArray(parsed)) return parsed;
  throw new Error('Data custom_fields peserta harus berupa objek');
};

const attendeeFieldValue = (attendee, key) => {
  const columns = {
    name: attendee.attendee_name ?? attendee.name,
    email: attendee.attendee_email ?? attendee.email,
    phone: attendee.attendee_phone ?? attendee.phone,
  };
  if (Object.prototype.hasOwnProperty.call(columns, key)) {
    return columns[key] ?? '';
  }

  const customFields = parseCustomFields(
    attendee.custom_fields ?? attendee.customFields
  );
  if (customFields[key] !== null && customFields[key] !== undefined) {
    return customFields[key];
  }
  if (key === 'organization') return attendee.organization ?? '';
  return '';
};

const buildAttendeeFormCsv = (rawFields, attendees) => {
  const { fields, errors } = normalizeAttendeeFields(rawFields);
  if (errors.length > 0) {
    const error = new Error(
      `Konfigurasi field peserta event tidak valid: ${errors.join('; ')}`
    );
    error.statusCode = 500;
    throw error;
  }

  const lines = [
    fields.map((field) => escapeCsvValue(field.label)).join(','),
  ];
  for (const attendee of attendees) {
    lines.push(
      fields
        .map((field) => escapeCsvValue(attendeeFieldValue(attendee, field.key)))
        .join(',')
    );
  }
  return `\uFEFF${lines.join('\r\n')}`;
};

module.exports = { buildAttendeeFormCsv };

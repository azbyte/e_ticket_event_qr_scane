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

const normalizeFieldsForCsv = (rawFields) => {
  const { fields, errors } = normalizeAttendeeFields(rawFields);
  if (errors.length > 0) {
    const error = new Error(
      `Konfigurasi field peserta event tidak valid: ${errors.join('; ')}`
    );
    error.statusCode = 500;
    throw error;
  }
  return fields;
};

const formatTimestamp = (value) => {
  if (value === null || value === undefined || value === '') return '';
  const date = value instanceof Date ? value : new Date(value);
  if (Number.isNaN(date.getTime())) return String(value);
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Asia/Jakarta',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    hour12: false,
  }).formatToParts(date);
  const get = (type) => parts.find((part) => part.type === type)?.value || '';
  return `${get('year')}-${get('month')}-${get('day')} ${get('hour')}:${get('minute')}`;
};

const buildAttendeeFormCsv = (rawFields, attendees) => {
  const fields = normalizeFieldsForCsv(rawFields);
  const lines = [fields.map((field) => escapeCsvValue(field.label)).join(',')];
  for (const attendee of attendees) {
    lines.push(
      fields
        .map((field) => escapeCsvValue(attendeeFieldValue(attendee, field.key)))
        .join(',')
    );
  }
  return `\uFEFF${lines.join('\r\n')}`;
};

const buildAttendeeRegistrationCsv = (rawFields, attendees) => {
  const fields = normalizeFieldsForCsv(rawFields);
  const configuredKeys = new Set(fields.map((field) => field.key));
  const historicalKeys = new Set();
  for (const attendee of attendees) {
    const customFields = parseCustomFields(
      attendee.custom_fields ?? attendee.customFields
    );
    for (const key of Object.keys(customFields)) {
      if (
        !configuredKeys.has(key) &&
        !['name', 'email', 'phone', 'organization'].includes(key)
      ) {
        historicalKeys.add(key);
      }
    }
  }
  const csvFields = [
    ...fields,
    ...[...historicalKeys]
      .sort((left, right) => left.localeCompare(right))
      .map((key) => ({ key, label: key })),
  ];
  const headers = [
    'No',
    ...csvFields.map((field) => field.label),
    'Waktu Pembayaran',
    'Waktu Selesai Pembayaran',
    'Kategori Tiket',
    'Harga Tiket',
    'Status Pembayaran',
    'Waktu Pendaftaran',
  ];
  const lines = [headers.map(escapeCsvValue).join(',')];

  attendees.forEach((attendee, index) => {
    const values = [
      attendee.registration_sequence ?? index + 1,
      ...csvFields.map((field) => attendeeFieldValue(attendee, field.key)),
      formatTimestamp(attendee.payment_started_at),
      formatTimestamp(attendee.paid_at),
      attendee.ticket_type,
      attendee.ticket_price,
      attendee.payment_status,
      formatTimestamp(attendee.registered_at),
    ];
    lines.push(values.map(escapeCsvValue).join(','));
  });

  return `\uFEFF${lines.join('\r\n')}`;
};

module.exports = { buildAttendeeFormCsv, buildAttendeeRegistrationCsv };

const asyncHandler = require('express-async-handler');
const registrations = require('../services/eventRegistrationService');
const logger = require('../utils/logger');

/**
 * Peserta yang berhasil mendaftar pada satu event (halaman Detail Event).
 *
 * Otorisasi ditegakkan di sini (bukan hanya di frontend): `findOwnedEvent`
 * menolak Organizer yang bukan pemilik event. Logika query dan penyusunan CSV
 * berada di `eventRegistrationService` agar daftar, pencarian, dan berkas
 * unduhan memakai definisi status yang sama.
 */

/** GET /api/events/:id/registrations?search=&limit= */
const listEventRegistrations = asyncHandler(async (req, res) => {
  const eventId = req.params.id || req.params.eventId;
  const event = await registrations.findOwnedEvent(eventId, req.user);

  const search = typeof req.query.search === 'string' ? req.query.search : '';
  const order = req.query.order === 'registration' ? 'registration' : 'latest';
  const { free, attendees } = await registrations.listRegisteredAttendees(
    eventId,
    { search, order }
  );
  const attendeeFieldConfig = registrations.getAttendeeFieldDefinitions(
    event.attendee_fields
  );
  if (attendeeFieldConfig.errors.length > 0) {
    logger.warn(
      'Invalid attendee form configuration while listing participants',
      { eventId, errors: attendeeFieldConfig.errors }
    );
  }

  const requestedLimit = Number.parseInt(req.query.limit, 10);
  const limit =
    Number.isFinite(requestedLimit) && requestedLimit > 0
      ? Math.min(requestedLimit, 200)
      : attendees.length;
  const limited = attendees.slice(0, limit);

  res.json({
    success: true,
    attendee_fields: attendeeFieldConfig.fields,
    ...(attendeeFieldConfig.errors.length > 0
      ? { attendee_fields_errors: attendeeFieldConfig.errors }
      : {}),
    // `count` = jumlah seluruh peserta yang cocok (dasar tombol unduh),
    // `returned` = jumlah baris pada respons ini.
    count: attendees.length,
    returned: limited.length,
    is_free_event: free,
    search: search.trim(),
    registrations: limited,
  });
});

/** GET /api/events/:id/registrations/export — CSV seluruh peserta. */
const exportEventRegistrationsCsv = asyncHandler(async (req, res) => {
  const eventId = req.params.id || req.params.eventId;
  const event = await registrations.findOwnedEvent(eventId, req.user);

  // Ekspor selalu memuat SELURUH peserta yang berhasil mendaftar, bukan hanya
  // hasil pencarian atau baris yang sedang tampil di layar.
  const { attendees } = await registrations.listRegisteredAttendees(eventId, {
    search: '',
    // Berkas selalu memakai nomor urut pendaftaran asli (bukan urutan bayar).
    order: 'registration',
  });
  const csv = registrations.buildCsv(attendees, event.attendee_fields);
  const fileName = registrations.buildCsvFileName(event.title);

  res.setHeader('Content-Type', 'text/csv; charset=utf-8');
  res.setHeader(
    'Content-Disposition',
    `attachment; filename="${fileName}"; filename*=UTF-8''${encodeURIComponent(fileName)}`
  );
  res.setHeader('X-Registration-Count', String(attendees.length));
  res.status(200).send(csv);
});

module.exports = {
  listEventRegistrations,
  exportEventRegistrationsCsv,
};

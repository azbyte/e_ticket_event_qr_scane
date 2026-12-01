const test = require('node:test');
const assert = require('node:assert/strict');
const registrations = require('../src/services/eventRegistrationService');
const {
  listEventRegistrations,
} = require('../src/controllers/eventRegistrationController');

test('participant list uses the owned event form configuration', async () => {
  const originalFindOwnedEvent = registrations.findOwnedEvent;
  const originalListRegisteredAttendees = registrations.listRegisteredAttendees;
  registrations.findOwnedEvent = async () => ({
    attendee_fields: [
      { key: 'name', label: 'Nama Lengkap', required: true },
      { key: 'email', label: 'Email', required: true },
      { key: 'nim', label: 'NIM', required: false },
    ],
  });
  registrations.listRegisteredAttendees = async () => ({
    free: true,
    attendees: [{ name: 'Ayu', email: 'ayu@example.com' }],
  });

  const response = {
    body: null,
    json(body) {
      this.body = body;
      return this;
    },
  };

  try {
    await listEventRegistrations(
      { params: { id: 'event-1' }, query: {}, user: { id: 'organizer-1' } },
      response,
      (error) => {
        if (error) throw error;
      }
    );
  } finally {
    registrations.findOwnedEvent = originalFindOwnedEvent;
    registrations.listRegisteredAttendees = originalListRegisteredAttendees;
  }

  assert.deepEqual(
    response.body.attendee_fields.map((field) => field.key),
    ['name', 'email', 'nim']
  );
  assert.equal(response.body.registrations.length, 1);
});

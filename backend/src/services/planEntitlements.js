const { getOne } = require('../config/db');

const FREE_TICKET_LIMIT = 100;

const getTicketLimitForOrganizer = async (organizerId, client = null) => {
  const sql = `
    SELECT pl.is_free, pl.max_tickets_per_event
    FROM subscriptions s
    JOIN plans pl ON pl.id = s.plan_id
    WHERE s.organizer_id = $1
      AND s.status = 'ACTIVE'
      AND s.starts_at <= NOW()
      AND s.ends_at > NOW()
    ORDER BY s.created_at DESC
    LIMIT 1`;
  const row = client
    ? (await client.query(sql, [organizerId])).rows[0]
    : await getOne(sql, [organizerId]);
  if (!row || row.is_free) return FREE_TICKET_LIMIT;
  const limit = Number(row.max_tickets_per_event);
  return Number.isSafeInteger(limit) && limit > 0 ? limit : FREE_TICKET_LIMIT;
};

const ticketQuotaAfterChange = (currentTotal, currentQuota, nextQuota) =>
  Number(currentTotal) - Number(currentQuota) + Number(nextQuota);

module.exports = {
  FREE_TICKET_LIMIT,
  getTicketLimitForOrganizer,
  ticketQuotaAfterChange,
};

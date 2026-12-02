// Notification wording, kept separate from delivery so it can be tested.

const rupees = (n) => '₹' + Math.round(Number(n) || 0).toLocaleString('en-IN');
const cap = (s) => (s ? s[0].toUpperCase() + s.slice(1) : s);
const shortId = (id) => String(id).slice(0, 6).toUpperCase();

/** E.164 for Indian numbers: "98765 43210" / "098765..." / "+91..." → "+919876543210". */
export function normalizePhone(raw) {
  const digits = String(raw ?? '').replace(/\D/g, '');
  if (digits.length === 10) return '+91' + digits;
  if (digits.length === 11 && digits.startsWith('0')) return '+91' + digits.slice(1);
  if (digits.length === 12 && digits.startsWith('91')) return '+' + digits;
  return null; // unknown format: don't guess
}

export function orderPlaced(orderId, order) {
  const id = shortId(orderId);
  const items = (order.items ?? []).map((i) => `${i.name} × ${i.qty}`).join(', ');
  return {
    customer: {
      title: 'Order placed',
      body: `Thanks${order.userName ? ' ' + order.userName : ''}! Order #${id} for ${rupees(order.total)} is confirmed.`,
      sms: `AquaNest: order #${id} for ${rupees(order.total)} received. We'll update you when it ships.`,
      subject: `AquaNest order #${id} confirmed`,
      email: `Hi ${order.userName || 'there'},\n\nThanks for your order #${id}.\n\nItems: ${items}\nTotal: ${rupees(order.total)}\nPayment: ${order.paymentMethod === 'cod' ? 'Cash on delivery' : 'Paid online'}\nDeliver to: ${order.address}\n\nWe'll let you know when it ships.\n\nAquaNest`,
    },
    admin: {
      title: `New ${order.role === 'dealer' ? 'dealer ' : ''}order ${rupees(order.total)}`,
      body: `#${id} from ${order.userName || order.userEmail}: ${items}`,
      subject: `New order #${id}: ${rupees(order.total)}`,
      email: `New order #${id}\n\nCustomer: ${order.userName} <${order.userEmail}> ${order.userPhone || ''}\nRole: ${order.role}\nItems: ${items}\nTotal: ${rupees(order.total)}\nPayment: ${order.paymentMethod}\nAddress: ${order.address}`,
    },
  };
}

export function orderStatusChanged(orderId, order) {
  const id = shortId(orderId);
  const status = order.status;
  return {
    title: `Order ${cap(status)}`,
    body: `Your order #${id} (${rupees(order.total)}) is now ${status}.`,
    sms: `AquaNest: your order #${id} is now ${status}.`,
    subject: `AquaNest order #${id}: ${status}`,
    email: `Hi ${order.userName || 'there'},\n\nYour order #${id} for ${rupees(order.total)} is now ${status}.\n\nAquaNest`,
    // SMS costs/limits: text only the milestones customers care about most.
    sendSms: ['shipped', 'delivered', 'cancelled'].includes(status),
  };
}

export function serviceBooked(request) {
  const when = request.preferredDate?.toDate?.().toDateString?.() ?? 'your preferred date';
  return {
    customer: {
      title: 'Service booked',
      body: `${request.type} request received for ${when}.`,
      sms: `AquaNest: your ${request.type} request for ${when} is received. We'll confirm the visit.`,
    },
    admin: {
      title: `New service request: ${request.type}`,
      body: `${request.userName} (${request.phone}): ${request.description}`,
      subject: `New service request: ${request.type}`,
      email: `Service request\n\nType: ${request.type}\nCustomer: ${request.userName}\nPhone: ${request.phone}\nPreferred date: ${when}\nDetails: ${request.description}`,
    },
  };
}

export function serviceStatusChanged(request) {
  return {
    title: `Service ${cap(request.status)}`,
    body: `Your ${request.type} request is now ${request.status}.`,
    sms: `AquaNest: your ${request.type} request is now ${request.status}.`,
  };
}

export function referralRewarded(friendName, percent) {
  return {
    title: 'You earned a referral reward',
    body: `${friendName || 'Your friend'} received their first order. You get ${percent}% off your next order.`,
  };
}

export function dealerStatusChanged(user) {
  const approved = user.dealerStatus === 'approved';
  return {
    title: approved ? 'Dealer account approved' : 'Dealer application update',
    body: approved
      ? 'You can now order at wholesale prices. Open AquaNest to start.'
      : 'Your dealer application was not approved. Contact AquaNest support for details.',
    subject: approved ? 'Your AquaNest dealer account is approved' : 'Your AquaNest dealer application',
  };
}

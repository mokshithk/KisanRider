import { TrendingUp, Landmark, Sprout, Wallet } from 'lucide-react';

export function formatInr(amount) {
  const num = Number(amount || 0);
  return `₹${num.toLocaleString('en-IN', {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  })}`;
}

export function buildFinancialCards(summary = {}, fallbackCards = {}) {
  const paid = summary.paid || {};
  const pending = summary.pending || {};

  const paidPendingLine = (key) =>
    `Paid: ${formatInr(paid[key])} • Pending: ${formatInr(pending[key])}`;

  return [
    {
      key: 'gmv',
      title: 'Gross Trade Value (GMV)',
      value: formatInr(summary.gross_trade_value ?? fallbackCards.gross_trade_value),
      subtitle: 'Total worth of crops transacted',
      secondaryText: paidPendingLine('gross_trade_value'),
      icon: TrendingUp,
      columnLabel: 'Gross Amount',
      description: 'Showing total crop value transacted across deliveries (weight × mandi rate).',
    },
    {
      key: 'platform_fee',
      title: 'Platform Revenue Earned',
      value: formatInr(summary.platform_revenue ?? fallbackCards.platform_revenue),
      badge: '2% Fee',
      subtitle: 'Commission earned by KisanRider',
      secondaryText: paidPendingLine('platform_revenue'),
      icon: Landmark,
      accent: true,
      columnLabel: 'Platform Fee (2%)',
      description: 'Showing the 2% platform commission earned by KisanRider across settlements.',
    },
    {
      key: 'farmer_payout',
      title: 'Farmer Crop Payouts',
      value: formatInr(summary.farmer_payouts ?? fallbackCards.farmer_payouts),
      subtitle: 'Net crop proceeds to farmers',
      secondaryText: paidPendingLine('farmer_payouts'),
      icon: Sprout,
      columnLabel: 'Farmer Net Payout',
      description: 'Showing net proceeds paid/owed to farmers after freight fare and 2% platform fee.',
    },
    {
      key: 'driver_payout',
      title: 'Driver Freight Payouts',
      value: formatInr(summary.driver_payouts ?? fallbackCards.driver_payouts),
      subtitle: 'Total transport fares to riders',
      secondaryText: paidPendingLine('driver_payouts'),
      icon: Wallet,
      columnLabel: 'Driver Fare',
      description: 'Showing total logistics freight fares earned by riders across deliveries.',
    },
  ];
}

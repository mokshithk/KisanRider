import React from 'react';
import { ArrowUpRight } from 'lucide-react';

export default function StatCard({
  title,
  value,
  subtitle,
  icon: Icon,
  badge,
  secondaryText,
  onClick,
  accent = false,
  active = false,
}) {
  const isInteractive = typeof onClick === 'function';
  const Component = isInteractive ? 'button' : 'div';

  const baseClasses =
    'w-full text-left bg-white rounded-xl border p-5 shadow-xs transition-all flex flex-col justify-between';
  const borderClasses = active
    ? 'border-forest ring-2 ring-forest/15 bg-emerald-50/30'
    : accent
    ? 'border-emerald-200/90 hover:border-forest/50'
    : 'border-surface-border hover:border-emerald-300/80';
  const interactiveClasses = isInteractive
    ? 'cursor-pointer hover:shadow-card hover:-translate-y-0.5 active:translate-y-0 focus:outline-none focus-visible:ring-2 focus-visible:ring-forest/30 group'
    : 'hover:shadow-card';

  return (
    <Component
      type={isInteractive ? 'button' : undefined}
      onClick={onClick}
      className={`${baseClasses} ${borderClasses} ${interactiveClasses}`}
    >
      <div className="w-full">
        <div className="flex items-center justify-between gap-2">
          <span className="text-[11px] font-semibold uppercase tracking-wider text-text-secondary group-hover:text-forest transition-colors">
            {title}
          </span>
          {Icon && (
            <div
              className={`p-2 rounded-lg shrink-0 transition-colors ${
                accent || active
                  ? 'bg-lime-subtle text-forest'
                  : 'bg-surface-subtle text-forest group-hover:bg-lime-subtle/70'
              }`}
            >
              <Icon className="w-4 h-4" />
            </div>
          )}
        </div>
        <div className="mt-3 flex items-baseline justify-between gap-2">
          <span className="text-2xl font-bold tracking-tight text-text-primary">
            {value}
          </span>
          {badge && (
            <span className="inline-flex items-center text-[11px] font-medium px-2 py-0.5 rounded-full bg-lime-subtle text-forest border border-lime-200 shrink-0">
              {badge}
            </span>
          )}
        </div>
      </div>
      {(subtitle || secondaryText || isInteractive) && (
        <div className="mt-2.5 w-full space-y-1">
          {subtitle && (
            <p className="text-xs text-text-secondary leading-snug">
              {subtitle}
            </p>
          )}
          {secondaryText && (
            <p className="text-[11px] font-medium text-text-muted leading-snug">
              {secondaryText}
            </p>
          )}
          {isInteractive && (
            <div className="pt-1 flex items-center text-[11px] font-semibold text-forest/80 group-hover:text-forest transition-colors">
              <span>View details</span>
              <ArrowUpRight className="w-3.5 h-3.5 ml-0.5 transition-transform group-hover:translate-x-0.5 group-hover:-translate-y-0.5" />
            </div>
          )}
        </div>
      )}
    </Component>
  );
}

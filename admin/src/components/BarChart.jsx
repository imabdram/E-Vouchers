import { useEffect, useRef, useState } from 'react';
import { formatMoney } from '../format';
import Icon from './Icon';

function niceStep(value) {
  const magnitude = 10 ** Math.floor(Math.log10(Math.max(value, 1)));
  const normalised = value / magnitude;
  let multiplier = 10;
  if (normalised <= 1) multiplier = 1;
  else if (normalised <= 2) multiplier = 2;
  else if (normalised <= 5) multiplier = 5;
  return multiplier * magnitude;
}

/**
 * Simple grouped bar chart: red = e-vouchers, slate = airtime sales.
 * Values are transaction counts; money totals appear in tooltips.
 */
export default function BarChart({
  data = [],
  height = 260,
  evoucherLabel = 'E-vouchers',
  saleLabel = 'Airtime sales',
  emptyTitle = 'No activity in this period',
  emptyText = 'Adjust the date range or filters to see transactions.',
  className = '',
}) {
  const chartRef = useRef(null);
  const [containerWidth, setContainerWidth] = useState(0);

  useEffect(() => {
    const element = chartRef.current;
    if (!element) return undefined;

    const measure = () => setContainerWidth(element.clientWidth || 0);
    measure();

    if (typeof ResizeObserver === 'undefined') {
      window.addEventListener('resize', measure);
      return () => window.removeEventListener('resize', measure);
    }

    const observer = new ResizeObserver(measure);
    observer.observe(element);
    return () => observer.disconnect();
  }, []);

  const normalised = data.map((item) => ({
    ...item,
    evoucher: Number(item.evoucher) || 0,
    sale: Number(item.sale) || 0,
    evoucherTotal: Number(item.evoucherTotal) || 0,
    saleTotal: Number(item.saleTotal) || 0,
  }));

  const counts = normalised.flatMap((item) => [item.evoucher, item.sale]);
  const rawMax = Math.max(0, ...counts);

  if (normalised.length === 0 || rawMax === 0) {
    return (
      <div ref={chartRef} className={`bar-chart ${className}`.trim()}>
        <div className="chart-empty">
          <span className="chart-empty-icon" aria-hidden="true">
            <Icon name="reports" size={26} />
          </span>
          <strong>{emptyTitle}</strong>
          <p>{emptyText}</p>
        </div>
      </div>
    );
  }

  const step = rawMax <= 4 ? 1 : niceStep(rawMax / 4);
  const max = Math.max(step, Math.ceil(rawMax / step) * step);
  const ticks = [];
  for (let value = 0; value <= max + step / 1000; value += step) {
    ticks.push(Math.round(value));
  }

  const width = Math.max(containerWidth || 640, 320);
  const margin = { top: 18, right: 18, bottom: 46, left: 52 };
  const plotWidth = width - margin.left - margin.right;
  const plotHeight = height - margin.top - margin.bottom;
  const groupWidth = plotWidth / normalised.length;
  const barGap = 3;
  const barWidth = Math.min(16, Math.max(4, (groupWidth - 10) / 2));
  const pairWidth = barWidth * 2 + barGap;
  const labelEvery = Math.max(1, Math.ceil(normalised.length / 20));

  const totalEvouchers = normalised.reduce((sum, item) => sum + item.evoucher, 0);
  const totalSales = normalised.reduce((sum, item) => sum + item.sale, 0);
  const summary = `${normalised.length} reporting buckets, ${totalEvouchers} e-vouchers and ${totalSales} sales.`;

  return (
    <div ref={chartRef} className={`bar-chart ${className}`.trim()}>
      <div className="chart-legend" aria-hidden="true">
        <span className="legend-item">
          <span className="legend-swatch swatch-red" />
          {evoucherLabel}
        </span>
        <span className="legend-item">
          <span className="legend-swatch swatch-slate" />
          {saleLabel}
        </span>
      </div>

      <div className="chart-scroll">
        <svg
          className="chart-svg"
          viewBox={`0 0 ${width} ${height}`}
          width={width}
          height={height}
          role="img"
          aria-label={`Grouped bar chart. ${summary}`}
        >
          <g className="chart-grid">
            {ticks.map((tick) => {
              const y = margin.top + plotHeight - (tick / max) * plotHeight;
              return (
                <g key={tick}>
                  <line
                    x1={margin.left}
                    x2={width - margin.right}
                    y1={y}
                    y2={y}
                    stroke="#E7EAEF"
                    strokeWidth="1"
                  />
                  <text
                    x={margin.left - 10}
                    y={y + 4}
                    textAnchor="end"
                    fill="#7B8496"
                    fontSize="11"
                  >
                    {tick}
                  </text>
                </g>
              );
            })}
          </g>

          {normalised.map((item, index) => {
            const groupStart = margin.left + index * groupWidth;
            const start = groupStart + groupWidth / 2 - pairWidth / 2;
            const evoucherHeight = (item.evoucher / max) * plotHeight;
            const saleHeight = (item.sale / max) * plotHeight;
            const showLabel =
              index % labelEvery === 0 || index === normalised.length - 1;

            return (
              <g key={`${item.day || item.label}-${index}`}>
                {item.evoucher > 0 ? (
                  <rect
                    x={start}
                    y={margin.top + plotHeight - evoucherHeight}
                    width={barWidth}
                    height={evoucherHeight}
                    rx={Math.min(3, barWidth / 2)}
                    fill="#E11929"
                  >
                    <title>
                      {`${item.fullLabel || item.label} · ${evoucherLabel}: ${item.evoucher} (${formatMoney(item.evoucherTotal)})`}
                    </title>
                  </rect>
                ) : null}
                {item.sale > 0 ? (
                  <rect
                    x={start + barWidth + barGap}
                    y={margin.top + plotHeight - saleHeight}
                    width={barWidth}
                    height={saleHeight}
                    rx={Math.min(3, barWidth / 2)}
                    fill="#22344A"
                  >
                    <title>
                      {`${item.fullLabel || item.label} · ${saleLabel}: ${item.sale} (${formatMoney(item.saleTotal)})`}
                    </title>
                  </rect>
                ) : null}
                {showLabel ? (
                  <text
                    x={groupStart + groupWidth / 2}
                    y={height - 18}
                    textAnchor="middle"
                    fill="#667085"
                    fontSize="11"
                  >
                    {item.label}
                  </text>
                ) : null}
              </g>
            );
          })}

          <line
            x1={margin.left}
            x2={width - margin.right}
            y1={margin.top + plotHeight}
            y2={margin.top + plotHeight}
            stroke="#D8DDE6"
            strokeWidth="1"
          />
        </svg>
      </div>
    </div>
  );
}

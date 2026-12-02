// Shared pieces for the material science machines (alloy furnace, material analyzer).

import { Fragment } from 'react';
import { Box, Table, Tooltip } from 'tgui-core/components';

export type MatsciStat = {
  label: string;
  value: number | string;
};

export type MatsciTrait = {
  name: string;
  strength: number;
  threshold: number;
  // Only on a new alloy's preview
  share?: number;
  carries?: boolean;
};

export type MatsciDetails = {
  tier: number;
  stats: MatsciStat[];
  resembles: string;
  traits: MatsciTrait[];
};

const SHORT_LABELS: Record<string, string> = {
  Sharpness: 'Sharp',
  Alloyability: 'Alloy',
  'Melts at': 'Melts',
};

export const Sprite = (props: { icon?: string; size?: number }) => {
  const { icon, size = 32 } = props;
  if (!icon) {
    return <Box inline width={`${size}px`} height={`${size}px`} />;
  }
  return (
    <img
      src={`data:image/png;base64,${icon}`}
      width={`${size}px`}
      height={`${size}px`}
      style={{ imageRendering: 'pixelated', verticalAlign: 'middle' }}
    />
  );
};

export const TierBadge = (props: { tier?: number }) => {
  if (!props.tier) {
    return null;
  }
  return (
    <Box
      inline
      ml={0.5}
      px={0.5}
      fontSize={0.8}
      color="label"
      style={{ border: '1px solid #40628a', verticalAlign: 'middle' }}
    >
      Tier {props.tier}
    </Box>
  );
};

// The six stats, `columns` to a row.
export const MaterialStats = (props: {
  stats: MatsciStat[];
  columns?: number;
}) => {
  const { stats, columns = 3 } = props;
  const rows: MatsciStat[][] = [];
  for (let i = 0; i < stats.length; i += columns) {
    rows.push(stats.slice(i, i + columns));
  }
  return (
    <Box inline>
      <Table fontSize={0.85}>
        {rows.map((row, i) => (
          <Table.Row key={i}>
            {row.map((stat) => (
              <Fragment key={stat.label}>
                <Table.Cell color="label" collapsing pr={0.5}>
                  {SHORT_LABELS[stat.label] || stat.label}
                </Table.Cell>
                <Table.Cell collapsing pr={1}>
                  {stat.value}
                </Table.Cell>
              </Fragment>
            ))}
          </Table.Row>
        ))}
      </Table>
    </Box>
  );
};

const TraitTag = (props: { trait: MatsciTrait }) => {
  const { trait } = props;
  const preview = trait.share !== undefined;
  let borderColor = '#555555';
  let color = '#e9c183';
  if (preview) {
    borderColor = trait.carries ? '#5ea832' : '#555555';
    color = trait.carries ? '#e9c183' : '#888888';
  }
  const tip = preview
    ? `${trait.share}% of the mix has it; needs ${trait.threshold}% to carry over.`
    : `Needs ${trait.threshold}% of an alloy to carry over.`;
  return (
    <Tooltip content={tip}>
      <Box
        inline
        px={0.5}
        mr={0.5}
        mb={0.25}
        fontSize={0.85}
        color={color}
        style={{
          border: `1px ${preview && !trait.carries ? 'dashed' : 'solid'} ${borderColor}`,
          background: '#262626',
        }}
      >
        {trait.name} {trait.strength}{' '}
        <Box inline color="label">
          {preview
            ? `${trait.share}% / ${trait.threshold}%`
            : `${trait.threshold}%`}
        </Box>
      </Box>
    </Tooltip>
  );
};

export const TraitTags = (props: { traits: MatsciTrait[] }) => {
  if (!props.traits.length) {
    return (
      <Box fontSize={0.85} color="label">
        No traits
      </Box>
    );
  }
  return (
    <Box>
      {props.traits.map((trait) => (
        <TraitTag key={trait.name} trait={trait} />
      ))}
    </Box>
  );
};

// Stats, what it resembles and traits; "Unknown" if unresearched.
export const MaterialDetails = (props: {
  details?: MatsciDetails | null;
  columns?: number;
}) => {
  const { details, columns } = props;
  if (!details) {
    return (
      <Box fontSize={0.85} color="average">
        Unknown
      </Box>
    );
  }
  return (
    <Box>
      <MaterialStats stats={details.stats} columns={columns} />
      <Box fontSize={0.85} my={0.25}>
        <Box inline color="label">
          Resembles
        </Box>{' '}
        {details.resembles}
      </Box>
      <TraitTags traits={details.traits} />
    </Box>
  );
};

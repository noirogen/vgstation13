import { useEffect, useRef, useState } from 'react';
import {
  Box,
  Button,
  ColorBox,
  LabeledList,
  NoticeBox,
  NumberInput,
  ProgressBar,
  Section,
  Stack,
  Table,
} from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';
import {
  MaterialDetails,
  type MatsciDetails,
  Sprite,
  TierBadge,
} from './common/Matsci';

type StoredMaterial = {
  id: string;
  name: string;
  icon: string;
  amount: number;
  alloy: boolean;
  in_mix: boolean;
  can_add: boolean;
  details: MatsciDetails | null;
};

type MixMaterial = {
  id: string;
  name: string;
  icon: string;
  parts: number;
  details: MatsciDetails | null;
};

type Result = {
  color: string;
  icon: string;
  error?: string;
  name?: string;
  standard?: boolean; // One of the ore processor's alloys: no details or colour of its own
  ratio?: string;
  sheets_per_batch?: number;
  details?: MatsciDetails | null;
  batches?: number;
  max_batches?: number;
  batch_time?: number;
};

type Data = {
  working: boolean;
  batches_left: number;
  batch_progress: number;
  batch_duration: number;
  stored_total: number;
  capacity: number;
  materials: StoredMaterial[];
  mix: MixMaterial[];
  empty_slots: number;
  max_parts: number;
  result: Result | null;
};

// The channels running from the mix into the result. They're cold while the furnace is idle; while it runs, molten metal
// fills them from the materials down to the result over each batch. Every segment is solid and overlaps the next at
// the corners; the glow is one filter over all the molten parts, so it wraps the joined shape instead of each piece.
const MOLTEN = '#ef7d33';
const CHANNEL = '#3b2a22';
// The lines reach the result this far through the batch; then the metal runs round the result's border.
const LINES_END = 0.8;

type Fill = 'down' | 'left' | 'right';

type Segment = {
  key: string;
  style: Record<string, string | number>;
  fill: Fill;
  amount: number; // 0 to 1
};

// How full a segment that fills between `from` and `to` of the batch is, `progress` of the way through it.
const fillBetween = (progress: number, from: number, to: number) =>
  Math.max(0, Math.min(1, (progress - from) / (to - from)));

const moltenStyle = (fill: Fill, amount: number) => {
  const size = `${amount * 100}%`;
  if (fill === 'down') {
    return { left: 0, right: 0, top: 0, height: size };
  }
  if (fill === 'right') {
    return { top: 0, bottom: 0, left: 0, width: size };
  }
  return { top: 0, bottom: 0, right: 0, width: size };
};

const Channels = (props: { segments: Segment[] }) => (
  <>
    {props.segments.map((seg) => (
      <Box
        key={seg.key}
        style={{ position: 'absolute', background: CHANNEL, ...seg.style }}
      />
    ))}
    <Box
      style={{
        position: 'absolute',
        inset: 0,
        filter: 'drop-shadow(0 0 2px #ff6a1a)',
        pointerEvents: 'none',
      }}
    >
      {props.segments.map(
        (seg) =>
          seg.amount > 0 && (
            <Box
              key={seg.key}
              style={{ position: 'absolute', overflow: 'hidden', ...seg.style }}
            >
              <Box
                style={{
                  position: 'absolute',
                  background: MOLTEN,
                  ...moltenStyle(seg.fill, seg.amount),
                }}
              />
            </Box>
          ),
      )}
    </Box>
  </>
);

// How far through the current batch the furnace is, counted on between updates so the metal flows smoothly.
const useBatchProgress = () => {
  const { data } = useBackend<Data>();
  const { working, batch_progress, batch_duration, batches_left } = data;
  const [now, setNow] = useState(Date.now());
  const last = useRef({ progress: 0, at: Date.now() });
  useEffect(() => {
    last.current = { progress: batch_progress, at: Date.now() };
  }, [batch_progress, batches_left, working]);
  useEffect(() => {
    if (!working) {
      return;
    }
    const timer = setInterval(() => setNow(Date.now()), 100);
    return () => clearInterval(timer);
  }, [working]);
  if (!working || !batch_duration) {
    return 0;
  }
  const elapsed = (now - last.current.at) / 1000;
  return Math.min(1, last.current.progress + elapsed / batch_duration);
};

export const AlloyFurnace = () => {
  const { data } = useBackend<Data>();
  const [showDetails, setShowDetails] = useState(false);
  return (
    <Window width={560} height={760}>
      <Window.Content scrollable>
        <Storage showDetails={showDetails} setShowDetails={setShowDetails} />
        <Mix />
      </Window.Content>
    </Window>
  );
};

const Storage = (props: {
  showDetails: boolean;
  setShowDetails: (value: boolean) => void;
}) => {
  const { act, data } = useBackend<Data>();
  const { showDetails, setShowDetails } = props;
  const { materials, working, stored_total, capacity } = data;
  return (
    <Section
      title="Storage"
      buttons={
        <>
          <Button
            icon="info"
            selected={showDetails}
            onClick={() => setShowDetails(!showDetails)}
          >
            Details
          </Button>
          <Button
            icon="eject"
            disabled={working || !stored_total}
            onClick={() => act('empty_storage')}
          >
            Empty
          </Button>
        </>
      }
    >
      <ProgressBar value={stored_total} maxValue={capacity} mb={1}>
        {stored_total} / {capacity} sheets
      </ProgressBar>
      {!materials.length && <Box color="label">Empty.</Box>}
      <Table>
        {materials.map((mat) => (
          <StoredRow key={mat.id} mat={mat} showDetails={showDetails} />
        ))}
      </Table>
    </Section>
  );
};

const StoredRow = (props: { mat: StoredMaterial; showDetails: boolean }) => {
  const { act, data } = useBackend<Data>();
  const { mat, showDetails } = props;
  return (
    <>
      <Table.Row
        className="candystripe"
        style={mat.in_mix ? { background: 'rgba(224, 96, 44, 0.15)' } : {}}
      >
        <Table.Cell collapsing>
          <Sprite icon={mat.icon} />
        </Table.Cell>
        <Table.Cell verticalAlign="middle">
          {mat.name}
          {!!mat.alloy && (
            <Box inline ml={0.5} color="label" fontSize={0.85}>
              alloy
            </Box>
          )}
          {showDetails && <TierBadge tier={mat.details?.tier} />}
        </Table.Cell>
        <Table.Cell collapsing verticalAlign="middle" textAlign="right" pr={1}>
          {mat.amount}
        </Table.Cell>
        <Table.Cell collapsing verticalAlign="middle">
          {mat.in_mix ? (
            <Button
              icon="minus"
              disabled={data.working}
              onClick={() => act('remove', { id: mat.id })}
            >
              Remove
            </Button>
          ) : (
            <Button
              icon="plus"
              disabled={!mat.can_add}
              onClick={() => act('add', { id: mat.id })}
            >
              Add
            </Button>
          )}
          <Button
            icon="eject"
            tooltip="Eject"
            disabled={data.working}
            onClick={() => act('eject', { id: mat.id })}
          />
        </Table.Cell>
      </Table.Row>
      {showDetails && (
        <Table.Row>
          <Table.Cell />
          <Table.Cell colSpan={3} pb={1}>
            <MaterialDetails details={mat.details} />
          </Table.Cell>
        </Table.Row>
      )}
    </>
  );
};

const PartsInput = (props: { mat: MixMaterial }) => {
  const { act, data } = useBackend<Data>();
  const { mat } = props;
  return (
    <Stack align="center" justify="center">
      <Stack.Item>
        <NumberInput
          className="AlloyFurnace__number"
          value={mat.parts}
          minValue={1}
          maxValue={data.max_parts > 0 ? data.max_parts : 999}
          step={1}
          width="2.5em"
          disabled={data.working}
          onChange={(value) => act('set_parts', { id: mat.id, parts: value })}
        />
      </Stack.Item>
      <Stack.Item width="2.5em">
        {mat.parts === 1 ? 'part' : 'parts'}
      </Stack.Item>
      <Stack.Item>
        <Button
          icon="times"
          tooltip="Remove"
          disabled={data.working}
          onClick={() => act('remove', { id: mat.id })}
        />
      </Stack.Item>
    </Stack>
  );
};

const Mix = () => {
  const { act, data } = useBackend<Data>();
  const { mix, working } = data;
  return (
    <Section
      title="Mix"
      buttons={
        <Button
          icon="times"
          disabled={working || !mix.length}
          onClick={() => act('clear')}
        >
          Clear
        </Button>
      }
    >
      <MixRows />
      <Result />
    </Section>
  );
};

// One row per material, draining down the right into the result.
const MixRows = () => {
  const { data } = useBackend<Data>();
  const { mix, empty_slots } = data;
  const progress = useBatchProgress() / LINES_END;
  // Along from each material, down the side a row at a time, then along and down into the result
  const busRows = mix.length + empty_slots;
  const flowing = mix.length > 0;
  const busFill = (row: number) =>
    fillBetween(
      progress,
      0.3 + (0.4 * row) / busRows,
      0.3 + (0.4 * (row + 1)) / busRows,
    );
  const busSegment = (row: number, top: string | number): Segment => ({
    key: 'bus',
    style: { left: '10px', width: '3px', top: top, bottom: 0 },
    fill: 'down',
    amount: busFill(row),
  });
  return (
    <Box>
      {mix.map((mat, i) => (
        <Stack key={mat.id} align="stretch">
          <Stack.Item grow py={0.25}>
            <Box p={0.5} style={{ border: '1px solid #40628a' }}>
              <Stack align="center">
                <Stack.Item>
                  <Sprite icon={mat.icon} />
                </Stack.Item>
                <Stack.Item grow>
                  <Box mb={0.25}>
                    {mat.name}
                    <TierBadge tier={mat.details?.tier} />
                  </Box>
                  <MaterialDetails details={mat.details} />
                </Stack.Item>
                <Stack.Item>
                  <PartsInput mat={mat} />
                </Stack.Item>
              </Stack>
            </Box>
          </Stack.Item>
          <Stack.Item width="20px" position="relative">
            <Channels
              segments={[
                {
                  key: 'along',
                  style: {
                    left: '-0.5em',
                    width: 'calc(0.5em + 13px)',
                    top: 'calc(50% - 1px)',
                    height: '3px',
                  },
                  fill: 'right',
                  amount: fillBetween(progress, 0, 0.3),
                },
                busSegment(i, i === 0 ? 'calc(50% - 1px)' : 0),
              ]}
            />
          </Stack.Item>
        </Stack>
      ))}
      {Array.from({ length: empty_slots }, (_, i) => (
        <Stack key={`empty${i}`} align="stretch">
          <Stack.Item grow py={0.25}>
            <Box
              color="label"
              textAlign="center"
              p={0.5}
              style={{ border: '1px dashed #555555' }}
            >
              Empty
            </Box>
          </Stack.Item>
          <Stack.Item width="20px" position="relative">
            {flowing && <Channels segments={[busSegment(mix.length + i, 0)]} />}
          </Stack.Item>
        </Stack>
      ))}
      <Box position="relative" height="1.5em">
        {flowing && (
          <Channels
            segments={[
              {
                key: 'down',
                style: {
                  right: '7px',
                  width: '3px',
                  top: 0,
                  height: 'calc(0.75em + 3px)',
                },
                fill: 'down',
                amount: fillBetween(progress, 0.7, 0.75),
              },
              {
                key: 'along',
                style: {
                  left: 'calc(50% - 1px)',
                  right: '7px',
                  top: '0.75em',
                  height: '3px',
                },
                fill: 'left',
                amount: fillBetween(progress, 0.75, 0.9),
              },
              {
                key: 'into',
                style: {
                  left: 'calc(50% - 1px)',
                  width: '3px',
                  top: '0.75em',
                  height: '0.75em',
                },
                fill: 'down',
                amount: fillBetween(progress, 0.9, 1),
              },
            ]}
          />
        )}
      </Box>
    </Box>
  );
};

// The result's border: the metal arrives at the top middle and runs both ways round to meet at the bottom middle.
const resultBorder = (progress: number): Segment[] => {
  const along = (from: number, to: number) =>
    fillBetween(
      progress,
      LINES_END + (1 - LINES_END) * from,
      LINES_END + (1 - LINES_END) * to,
    );
  const edge = '2px';
  return [
    {
      key: 'topLeft',
      style: { left: 0, width: '50%', top: 0, height: edge },
      fill: 'left',
      amount: along(0, 0.3),
    },
    {
      key: 'topRight',
      style: { left: '50%', right: 0, top: 0, height: edge },
      fill: 'right',
      amount: along(0, 0.3),
    },
    {
      key: 'left',
      style: { left: 0, width: edge, top: 0, bottom: 0 },
      fill: 'down',
      amount: along(0.3, 0.7),
    },
    {
      key: 'right',
      style: { right: 0, width: edge, top: 0, bottom: 0 },
      fill: 'down',
      amount: along(0.3, 0.7),
    },
    {
      key: 'bottomLeft',
      style: { left: 0, width: '50%', bottom: 0, height: edge },
      fill: 'right',
      amount: along(0.7, 1),
    },
    {
      key: 'bottomRight',
      style: { left: '50%', right: 0, bottom: 0, height: edge },
      fill: 'left',
      amount: along(0.7, 1),
    },
  ];
};

const Result = () => {
  const { act, data } = useBackend<Data>();
  const { result, working, batches_left } = data;
  const progress = useBatchProgress();
  if (!result) {
    return (
      <Box mt={1} p={1} color="label" style={{ border: '1px dashed #555555' }}>
        Add two or more materials.
      </Box>
    );
  }
  const known = !!result.name;
  return (
    <Box
      p={1}
      position="relative"
      style={{ background: 'rgba(224, 96, 44, 0.06)' }}
    >
      <Channels segments={resultBorder(progress)} />
      <Stack align="center" mb={0.5}>
        <Stack.Item grow bold fontSize={1.1}>
          {result.name || 'New alloy'}
          <TierBadge tier={result.details?.tier} />
        </Stack.Item>
        {known && !!result.details && (
          <Stack.Item>
            <Button icon="print" onClick={() => act('print')}>
              Print
            </Button>
          </Stack.Item>
        )}
      </Stack>
      <Stack>
        <Stack.Item>
          <Sprite icon={result.icon} size={64} />
          {!result.standard && (
            <Box textAlign="center">
              <ColorBox color={result.color} />
            </Box>
          )}
        </Stack.Item>
        <Stack.Item grow>
          {result.error ? (
            <NoticeBox danger>{result.error}</NoticeBox>
          ) : (
            <>
              <LabeledList>
                <LabeledList.Item label="Ratio">
                  {result.ratio}
                </LabeledList.Item>
                <LabeledList.Item label="Per batch">
                  {result.sheets_per_batch}{' '}
                  {result.sheets_per_batch === 1 ? 'sheet' : 'sheets'},{' '}
                  {result.batch_time}s
                </LabeledList.Item>
              </LabeledList>
              {!result.standard && (
                <Box mt={0.5}>
                  <MaterialDetails details={result.details} />
                </Box>
              )}
            </>
          )}
        </Stack.Item>
      </Stack>
      {!result.error && (
        <Box mt={1}>
          {working ? (
            <Stack align="center">
              <Stack.Item grow color="average">
                Alloying: {batches_left}{' '}
                {batches_left === 1 ? 'batch' : 'batches'} left
              </Stack.Item>
              <Stack.Item>
                <Button icon="stop" color="bad" onClick={() => act('stop')}>
                  Stop
                </Button>
              </Stack.Item>
            </Stack>
          ) : (
            <Stack align="center">
              <Stack.Item color="label">Batches</Stack.Item>
              <Stack.Item>
                <NumberInput
                  className="AlloyFurnace__number"
                  value={result.batches || 1}
                  minValue={1}
                  maxValue={Math.max(1, result.max_batches || 1)}
                  step={1}
                  width="3em"
                  onChange={(value) => act('set_batches', { batches: value })}
                />
              </Stack.Item>
              <Stack.Item>
                <Button
                  disabled={!result.max_batches}
                  onClick={() => act('max_batches')}
                >
                  Max ({result.max_batches})
                </Button>
              </Stack.Item>
              <Stack.Item grow />
              <Stack.Item>
                <Button
                  icon="fire"
                  disabled={!result.max_batches}
                  tooltip={known ? undefined : 'New alloy: you name it first.'}
                  onClick={() => act('start')}
                >
                  Start
                </Button>
              </Stack.Item>
            </Stack>
          )}
        </Box>
      )}
    </Box>
  );
};

import {
  Box,
  Button,
  LabeledList,
  NoticeBox,
  ProgressBar,
  Section,
  Stack,
} from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';
import {
  MaterialDetails,
  type MatsciDetails,
  Sprite,
  TierBadge,
} from './common/Matsci';

type Component = {
  name: string;
  share: number;
  icon: string;
  details: MatsciDetails | null;
};

type ActiveTrait = {
  name: string;
  strength: number;
  desc: string;
};

type StatChange = {
  label: string;
  old: number;
  new: number;
};

type Data = {
  loaded: boolean;
  is_item: boolean;
  scanning: boolean;
  icon?: string;
  name?: string;
  scan_time?: number;
  progress?: number;
  time_left?: number;
  // Sheets and ore
  details?: MatsciDetails | null;
  // Items
  composition?: Component[];
  all_known?: boolean;
  active_traits?: ActiveTrait[];
  stat_changes?: StatChange[];
};

export const MaterialAnalyzer = () => {
  const { data } = useBackend<Data>();
  return (
    <Window width={480} height={600}>
      <Window.Content scrollable>
        {data.loaded ? <Loaded /> : <NoticeBox>Nothing loaded.</NoticeBox>}
      </Window.Content>
    </Window>
  );
};

const Loaded = () => {
  const { act, data } = useBackend<Data>();
  const { is_item, scanning, icon, name, details, all_known } = data;
  let status;
  if (is_item) {
    status = all_known ? (
      <Box color="good">Known</Box>
    ) : (
      <Box color="average">Has unknown materials</Box>
    );
  } else {
    status = details ? (
      <Box color="good">Known</Box>
    ) : (
      <Box color="average">Unknown</Box>
    );
  }
  return (
    <>
      <Section
        title={is_item ? 'Item' : 'Sample'}
        buttons={
          <>
            <Button
              icon="search"
              disabled={scanning}
              tooltip={`${data.scan_time}s`}
              onClick={() => act('scan')}
            >
              Analyze
            </Button>
            <Button
              icon="eject"
              disabled={scanning}
              onClick={() => act('eject')}
            >
              Eject
            </Button>
          </>
        }
      >
        <Stack>
          <Stack.Item>
            <Sprite icon={icon} size={64} />
          </Stack.Item>
          <Stack.Item grow>
            <Box bold mb={0.25}>
              {name}
              {!is_item && <TierBadge tier={details?.tier} />}
            </Box>
            {status}
            {!is_item && !!details && (
              <Box mt={0.5}>
                <MaterialDetails details={details} />
              </Box>
            )}
          </Stack.Item>
        </Stack>
        {!!scanning && (
          <ProgressBar mt={1} value={data.progress || 0} color="average">
            {data.time_left}s
          </ProgressBar>
        )}
      </Section>
      {!!is_item && <ItemBreakdown />}
    </>
  );
};

const ItemBreakdown = () => {
  const { data } = useBackend<Data>();
  const {
    composition = [],
    all_known,
    active_traits = [],
    stat_changes = [],
  } = data;
  return (
    <>
      <Section title="Composition">
        {composition.map((part) => (
          <Box
            key={part.name}
            p={0.5}
            mb={0.5}
            style={{ border: '1px solid #40628a' }}
          >
            <Stack>
              <Stack.Item>
                <Sprite icon={part.icon} />
              </Stack.Item>
              <Stack.Item grow>
                <Stack mb={0.25}>
                  <Stack.Item grow>
                    {part.details ? part.name : 'Unknown material'}
                    <TierBadge tier={part.details?.tier} />
                  </Stack.Item>
                  <Stack.Item bold>{part.share}%</Stack.Item>
                </Stack>
                {!!part.details && <MaterialDetails details={part.details} />}
              </Stack.Item>
            </Stack>
          </Box>
        ))}
      </Section>
      {!!all_known && (
        <Section title="Active traits">
          {active_traits.length ? (
            <LabeledList>
              {active_traits.map((trait) => (
                <LabeledList.Item
                  key={trait.name}
                  label={`${trait.name} ${trait.strength}`}
                >
                  {trait.desc}
                </LabeledList.Item>
              ))}
            </LabeledList>
          ) : (
            <Box color="label">None</Box>
          )}
        </Section>
      )}
      {!!all_known && stat_changes.length > 0 && (
        <Section title="Changed by its materials">
          <LabeledList>
            {stat_changes.map((change) => (
              <LabeledList.Item key={change.label} label={change.label}>
                {change.old} &rarr;{' '}
                <Box inline bold>
                  {change.new}
                </Box>
              </LabeledList.Item>
            ))}
          </LabeledList>
        </Section>
      )}
    </>
  );
};

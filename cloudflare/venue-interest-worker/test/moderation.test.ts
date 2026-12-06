import { describe, expect, it } from 'vitest';

import { foldName, moderateGroupName } from '../src/groups/moderation';

describe('moderateGroupName', () => {
  it.each([
    'Synthetic Hiking Society',
    'Scunthorpe Society',
    'Penistone Walkers',
    'Fagan Society',
    'Cockburn Hall Netball',
    'Sussex Debating Union',
    'Arsenal Supporters',
    'Analytics Club',
    'Classic Cars',
    'Hancock Fan Club',
    'Cocktail Society',
    'Bangkok Street Food',
    'Pass the Port Society',
    'Éirinn Gaelic Society',
    'Société des Échecs',
    'Universität Chor',
    '日本語 Society',
    'Strasse Runners',
  ])('clears %s', (name) => {
    expect(moderateGroupName(name)).toBe('clear');
  });

  it.each([
    'fuck society',
    'FUCK',
    'Fvck Society',
    'fuuuuck club',
    'ｆｕｃｋ club',
    'f​u​c​k club',
    'f u c k club',
    'f.u.c.k',
    'fu-ck',
    'fück soc',
    'Chess Cunt Club',
    'Putain Society',
    'Les ENCULÉS',
    'Arschloch Verein',
    'Stronzo Club',
    'filho da puta fc',
    'Klootzak Klub',
    'Cazzo Cazzo',
    'Puttana Society',
    'Les Connards',
  ])('rejects %s', (name) => {
    expect(moderateGroupName(name)).toBe('reject');
  });

  it.each([
    'Sex Education Society',
    'Rape Crisis Society',
    'Dick Whittington Society',
    'Anal Retentive Chess',
    'Dyke March Collective',
    'Merde Society',
    'Mierda Fans',
    'Scheiße Verein',
    'Shit Happens Society',
    'a s s society',
    'visit www.example.org',
    'join me@example.com',
    'call 07700 900123',
    '!!!',
    '😀😀',
  ])('keeps %s for review', (name) => {
    expect(moderateGroupName(name)).toBe('review');
  });

  it('folds case, accents, compatibility forms, sharp s and invisible characters', () => {
    expect(foldName('ＥNCULÉ​ ß')).toBe('encule ss');
  });

  it('is deterministic across calls', () => {
    expect(moderateGroupName('fuck')).toBe('reject');
    expect(moderateGroupName('fuck')).toBe('reject');
    expect(moderateGroupName('Hiking')).toBe('clear');
  });
});

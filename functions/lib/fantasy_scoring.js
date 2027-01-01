"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.defaultFantasyRules = void 0;
exports.rulesFromMap = rulesFromMap;
exports.scoreFantasyEntry = scoreFantasyEntry;
exports.defaultFantasyRules = {
    run: 1,
    milestone10: 4,
    milestone20: 8,
    milestone30: 12,
    milestone50: 16,
    duck: -2,
    dotBall: 1,
    wicket: 20,
    wicket2: 2,
    wicket3: 4,
    wicket4: 8,
    wicket5: 12,
    maiden: 12,
    catchPoints: 8,
    catch3Bonus: 4,
    stumping: 12,
    runOut: 12,
    captainMultiplier: 2,
    viceCaptainMultiplier: 1.5,
};
function rulesFromMap(map) {
    if (!map)
        return { ...exports.defaultFantasyRules };
    const read = (key) => {
        const value = map[key];
        return typeof value === 'number' ? value : exports.defaultFantasyRules[key];
    };
    return {
        run: read('run'),
        milestone10: read('milestone10'),
        milestone20: read('milestone20'),
        milestone30: read('milestone30'),
        milestone50: read('milestone50'),
        duck: read('duck'),
        dotBall: read('dotBall'),
        wicket: read('wicket'),
        wicket2: read('wicket2'),
        wicket3: read('wicket3'),
        wicket4: read('wicket4'),
        wicket5: read('wicket5'),
        maiden: read('maiden'),
        catchPoints: read('catchPoints'),
        catch3Bonus: read('catch3Bonus'),
        stumping: read('stumping'),
        runOut: read('runOut'),
        captainMultiplier: read('captainMultiplier'),
        viceCaptainMultiplier: read('viceCaptainMultiplier'),
    };
}
function playerKey(name) {
    return name
        .toLowerCase()
        .replace(/[^a-z0-9]+/g, ' ')
        .trim()
        .replace(/\s+/g, ' ');
}
function samePlayer(a, b) {
    const left = playerKey(a);
    const right = playerKey(b);
    return left.length > 0 && left === right;
}
function wicketKind(raw) {
    if (!raw || !raw.trim())
        return null;
    const value = raw.toLowerCase().replace(/ /g, '');
    if (value.includes('catch') || value === 'caught' || value === 'c')
        return 'caught';
    if (value.includes('stump'))
        return 'stumped';
    if (value.includes('runout'))
        return 'runOut';
    return null;
}
function fieldingFromDismissal(dismissal) {
    if (!dismissal || !dismissal.trim())
        return null;
    const text = dismissal.trim();
    const caught = /^c\s+(.+?)\s+b\s+/i.exec(text);
    if (caught)
        return [caught[1].trim(), 'caught'];
    const caughtBowled = /^c\s*&\s*b\s+(.+)$/i.exec(text);
    if (caughtBowled)
        return [caughtBowled[1].trim(), 'caught'];
    const stumped = /^st\s+(.+?)\s+b\s+/i.exec(text);
    if (stumped)
        return [stumped[1].trim(), 'stumped'];
    const runOut = /run\s*out\s*\((.+?)\)|run\s*out\s+(.+)$/i.exec(text);
    if (runOut) {
        const fielders = `${runOut[1] || runOut[2] || ''}`.trim();
        const first = fielders.split(/\s*\/\s*|\s+and\s+/i)[0]?.trim() || '';
        if (first)
            return [first, 'runOut'];
    }
    return null;
}
function scoreFantasyEntry(score, entry, rules) {
    const raw = {};
    const add = (player, pts) => {
        const name = (player || '').trim();
        if (!name || pts === 0)
            return;
        raw[name] = (raw[name] || 0) + pts;
    };
    const catches = {};
    const stumpings = {};
    const runOuts = {};
    const credit = (player, kind) => {
        const name = player.trim();
        if (!name)
            return;
        if (kind === 'caught')
            catches[name] = (catches[name] || 0) + 1;
        if (kind === 'stumped')
            stumpings[name] = (stumpings[name] || 0) + 1;
        if (kind === 'runOut')
            runOuts[name] = (runOuts[name] || 0) + 1;
    };
    const inningsList = Array.isArray(score.innings) ? score.innings : [];
    for (const innings of inningsList) {
        const batters = Array.isArray(innings.batters) ? innings.batters : [];
        for (const batter of batters) {
            const runs = Number(batter.runs) || 0;
            const balls = Number(batter.balls) || 0;
            const out = batter.out === true;
            if (balls === 0 && runs === 0 && !out)
                continue;
            if (runs !== 0)
                add(batter.name, runs * rules.run);
            if (runs >= 10)
                add(batter.name, rules.milestone10);
            if (runs >= 20)
                add(batter.name, rules.milestone20);
            if (runs >= 30)
                add(batter.name, rules.milestone30);
            if (runs >= 50)
                add(batter.name, rules.milestone50);
            if (out && runs === 0)
                add(batter.name, rules.duck);
        }
        const events = Array.isArray(innings.events) ? innings.events : [];
        let fieldingFromEvents = false;
        for (const event of events) {
            const legal = event.legalBall !== false;
            if (legal && (event.kind || 'legal') === 'legal' && (Number(event.runs) || 0) === 0) {
                add(event.bowler || innings.currentBowler, rules.dotBall);
            }
            const fielder = `${event.fielder || ''}`.trim();
            const kind = wicketKind(event.wicket);
            if (fielder && kind) {
                fieldingFromEvents = true;
                credit(fielder, kind);
            }
        }
        const bowlers = Array.isArray(innings.bowlers) ? innings.bowlers : [];
        for (const bowler of bowlers) {
            const balls = Number(bowler.balls) || 0;
            const wickets = Number(bowler.wickets) || 0;
            const maidens = Number(bowler.maidens) || 0;
            if (balls === 0 && wickets === 0 && maidens === 0)
                continue;
            if (wickets > 0)
                add(bowler.name, wickets * rules.wicket);
            if (wickets >= 2)
                add(bowler.name, rules.wicket2);
            if (wickets >= 3)
                add(bowler.name, rules.wicket3);
            if (wickets >= 4)
                add(bowler.name, rules.wicket4);
            if (wickets >= 5)
                add(bowler.name, rules.wicket5);
            if (maidens > 0)
                add(bowler.name, maidens * rules.maiden);
        }
        if (!fieldingFromEvents) {
            for (const batter of batters) {
                const parsed = fieldingFromDismissal(batter.dismissal);
                if (!parsed)
                    continue;
                credit(parsed[0], parsed[1]);
            }
        }
    }
    for (const [name, count] of Object.entries(catches)) {
        add(name, count * rules.catchPoints);
        if (count >= 3)
            add(name, rules.catch3Bonus);
    }
    for (const [name, count] of Object.entries(stumpings)) {
        add(name, count * rules.stumping);
    }
    for (const [name, count] of Object.entries(runOuts)) {
        add(name, count * rules.runOut);
    }
    const players = Array.isArray(entry.players) ? entry.players : [];
    const byPlayer = {};
    let total = 0;
    for (const player of players) {
        const name = `${player.name || ''}`;
        let pts = 0;
        for (const [scoredName, value] of Object.entries(raw)) {
            if (samePlayer(scoredName, name))
                pts += value;
        }
        const captain = `${entry.captain || ''}`;
        const viceCaptain = `${entry.viceCaptain || ''}`;
        if (captain && samePlayer(name, captain)) {
            pts *= rules.captainMultiplier;
        }
        else if (viceCaptain && samePlayer(name, viceCaptain)) {
            pts *= rules.viceCaptainMultiplier;
        }
        byPlayer[name] = pts;
        total += pts;
    }
    return { total, byPlayer };
}

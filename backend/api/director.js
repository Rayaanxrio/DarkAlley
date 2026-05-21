const https = require('https');

module.exports = async (req, res) => {
  // Enable CORS
  res.setHeader('Access-Control-Allow-Credentials', true);
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET,OPTIONS,PATCH,DELETE,POST,PUT');
  res.setHeader(
    'Access-Control-Allow-Headers',
    'X-CSRF-Token, X-Requested-With, Accept, Accept-Version, Content-Length, Content-MD5, Content-Type, Date, X-Api-Version'
  );

  if (req.method === 'OPTIONS') {
    res.status(200).end();
    return;
  }

  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Method not allowed. Use POST.' });
  }

  const { type, metrics } = req.body || {};

  if (!type || !metrics) {
    return res.status(400).json({ error: 'Missing type or metrics in request body.' });
  }

  // Retrieve credentials from environment variables
  const apiKey = process.env.GEMINI_API_KEY;
  const projectNumber = process.env.GOOGLE_CLOUD_PROJECT_NUMBER;
  const region = process.env.GOOGLE_CLOUD_REGION || "us-central1";
  const useVertex = process.env.USE_VERTEX !== 'false'; // Default to true since we verified Vertex

  // Validation: Check for required environment variables
  if (!apiKey) {
    return res.status(500).json({
      error: 'Configuration Error',
      details: 'GEMINI_API_KEY environment variable is not defined on the backend server.'
    });
  }

  if (useVertex && !projectNumber) {
    return res.status(500).json({
      error: 'Configuration Error',
      details: 'GOOGLE_CLOUD_PROJECT_NUMBER environment variable is required when USE_VERTEX is enabled.'
    });
  }

  // Generate the appropriate prompt based on type
  let prompt = '';

  if (type === 'director') {
    prompt = `
You are the strategic AI Director of DARKALLEY, a fast cyberpunk platformer.

Think like a pacing designer, not a random spawner. Choose one next wave that
keeps the player addicted through a clear rhythm: teach, pressure, punish,
relieve, or escalate. Prefer fewer, smarter decisions over constant changes.

You must reason over:
- current act and legal enemy unlocks
- remaining Gemini calls for this act
- recent encounters, avoiding stale repetition
- deaths, damage, combo, dash/jump habits, and movement progress
- current tension and pacing phase
- whether the next wave should punish, pressure, teach, relieve, or escalate
- boss support only when the player has proved they can handle it

Input metrics:
${JSON.stringify(metrics, null, 2)}

Return STRICT JSON:
{
"observed": "",
"inferredSkill": "",
"pacingMode": "stable",
"encounterStrategy": "mixed_patrol",
"bossAggressionMultiplier": 1.0,
"checkpointSpacingAdjustment": 1.0,
"spawnSupportEnemies": false,
"narrativeLine": "",
"reason": "",
"actions": {
"difficultyMultiplier": 1.0,
"enemyHealthMultiplier": 1.0,
"enemyAggression": 1.0,
"spawnRateMultiplier": 1.0,
"counterEnemyType": "",
"encounterType": "",
"enemySequence": ["zombie", "gangster"],
"formation": "staggered",
"pressureStyle": "balanced",
"spawnCount": 2,
"tensionAdjustment": 0
}
}

Rules:
Do NOT produce impossible scenarios.
Keep adjustments within safe range (0.8-1.3 multipliers).
Checkpoints must not be too close.
Increase checkpoint spacing if player is strong.
Decrease spacing slightly if player is struggling.
Respect legalEnemies exactly; if microwave is not legal, do not request it.
Use recovery_wave only when the player is weak, recently died, or tension is too high.
If recentEncounters are repetitive and player health is stable, introduce a legal non-zombie enemy.
Allowed encounterType values: zombie_swarm, gangster_ambush, microwave_rush, mixed_patrol, recovery_wave.
Allowed encounterStrategy values: zombie_swarm, gangster_ambush, microwave_rush, mixed_patrol, recovery_wave.
Allowed pacingMode values: aggressive, relief, escalate, stable.
Allowed enemySequence values: zombie, gangster, microwave. Use 0-6 entries.
Allowed formation values: line, staggered, pincer, frontload, backload.
Allowed pressureStyle values: rush, ranged_counter, elite_pressure, recovery, balanced.
Return JSON only.
`;
  } else if (type === 'boss') {
    prompt = `
You are the DARKALLEY boss director.
Choose the next boss encounter from runtime metrics.

Metrics:
${JSON.stringify(metrics, null, 2)}

Return STRICT JSON only:
{
"bossType": "daemon",
"spawnSupportEnemies": false,
"supportEnemyType": "zombie",
"phaseAggressionMultiplier": 1.0,
"reason": ""
}

Allowed bossType: daemon, mino.
Allowed supportEnemyType: zombie, gangster.
If player dominant or pro, allow support enemies.
If player struggling or beginner, choose solo boss.
Clamp phaseAggressionMultiplier conceptually to 0.85-1.25.
`;
  } else if (type === 'verdict') {
    prompt = `
Evaluate if this DARKALLEY boss fight was fair.
Metrics:
${JSON.stringify(metrics, null, 2)}
Return STRICT JSON only:
{"verdict":"","futureAggressionMultiplier":1.0}
Clamp futureAggressionMultiplier to 0.85-1.2.
`;
  } else if (type === 'challenges') {
    prompt = `
You generate a micro-challenge pool for DARKALLEY, a 2D cyberpunk platformer.
Player can run, jump, dash, crouch, attack. Enemies: zombie, gangster, microwave, daemon, mino.
Metrics: kills, distance, time, damageTaken, dashUsage, jumpCount, comboCount.

Generate 8 fair short challenges. Use only measurable metrics. Return strict JSON only.
Schema: {"challenges":[{"id":"c1","title":"","type":"","target":0,"timeLimit":30,"conditions":{"enemyType":null,"noDash":false,"maxDamageTaken":null,"minCombo":null},"reward":{"type":"","value":1,"duration":10},"difficulty":"","reason":""}]}

Challenge Types: kill, distance, survive, combo, checkpoint.
Reward Types: speed_boost, damage_boost, stamina_boost, health_restore.
Difficulty: easy, medium, hard.
`;
  } else {
    return res.status(400).json({ error: `Unknown request type: ${type}` });
  }

  // Determine endpoint URL and request payload structure
  let endpointUrl = '';
  let payload = {};

  if (useVertex) {
    endpointUrl = `https://${region}-aiplatform.googleapis.com/v1/projects/${projectNumber}/locations/${region}/publishers/google/models/gemini-2.5-flash:generateContent?key=${apiKey}`;
    payload = {
      contents: [{
        role: "user",
        parts: [{ text: prompt }]
      }]
    };
  } else {
    // Google AI Studio endpoint
    endpointUrl = `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${apiKey}`;
    payload = {
      contents: [{
        parts: [{ text: prompt }]
      }]
    };
  }

  const payloadString = JSON.stringify(payload);

  // Send request to Google AI / Vertex gateway
  const requestOptions = {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'Content-Length': Buffer.byteLength(payloadString)
    }
  };

  const forwardReq = https.request(endpointUrl, requestOptions, (forwardRes) => {
    let rawData = '';
    forwardRes.on('data', (chunk) => { rawData += chunk; });
    forwardRes.on('end', () => {
      try {
        const responseJson = JSON.parse(rawData);

        if (forwardRes.statusCode !== 200) {
          return res.status(forwardRes.statusCode).json({
            error: 'Upstream model error',
            details: responseJson
          });
        }

        // Parse text from response
        const candidate = responseJson.candidates && responseJson.candidates[0];
        const text = candidate && candidate.content && candidate.content.parts && candidate.content.parts[0] && candidate.content.parts[0].text;

        if (!text) {
          return res.status(500).json({ error: 'Model response was empty or missing content parts.', raw: responseJson });
        }

        // Strip markdown backticks if any
        const cleanJsonStr = text.replace(/```json/g, '').replace(/```/g, '').trim();
        const decisionJson = JSON.parse(cleanJsonStr);

        return res.status(200).json(decisionJson);
      } catch (err) {
        return res.status(500).json({
          error: 'Failed to parse model response as JSON.',
          details: err.message,
          rawResponse: rawData
        });
      }
    });
  });

  forwardReq.on('error', (err) => {
    return res.status(500).json({ error: 'HTTP request to model endpoint failed.', details: err.message });
  });

  forwardReq.write(payloadString);
  forwardReq.end();
};

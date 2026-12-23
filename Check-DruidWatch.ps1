$ErrorActionPreference = 'Stop'

git -C $PSScriptRoot diff --check HEAD --
if ($LASTEXITCODE -ne 0) {
    throw 'Git diff check failed.'
}

$source = Join-Path $PSScriptRoot 'DruidWatch'
$tocVersion = @(Select-String -LiteralPath (Join-Path $source 'DruidWatch.toc') -Pattern '^## Version:\s*(\d+\.\d+\.\d+)(?:\s.*)?$')
$guideVersion = @(Select-String -LiteralPath (Join-Path $source 'README.txt') -Pattern '^DruidWatch (\d+\.\d+\.\d+)(?:\s.*)?$')
$projectVersion = @(Select-String -LiteralPath (Join-Path $PSScriptRoot 'README.md') -Pattern '^DruidWatch (\d+\.\d+\.\d+)(?:\s.*)?$')
if ($tocVersion.Count -ne 1 -or $guideVersion.Count -ne 1 -or $projectVersion.Count -ne 1 -or
    $tocVersion[0].Matches[0].Groups[1].Value -ne $guideVersion[0].Matches[0].Groups[1].Value -or
    $tocVersion[0].Matches[0].Groups[1].Value -ne $projectVersion[0].Matches[0].Groups[1].Value) {
    throw 'DruidWatch.toc, README.txt, and README.md must declare the same version.'
}

$node = Get-Command node -CommandType Application -ErrorAction SilentlyContinue
if (!$node) {
    throw 'Node.js is required to run the bundled Lua parser. Add node to PATH and retry.'
}
$parser = Join-Path $PSScriptRoot 'tools/luaparse-0.3.1/luaparse.js'
$luaFiles = @(Get-ChildItem -LiteralPath $source -Filter '*.lua' -File -Recurse | Sort-Object FullName)
if (!$luaFiles) {
    throw "No Lua files found in '$source'."
}
$luaPaths = $luaFiles.FullName

@'
const fs = require('node:fs');
const [parserPath, ...files] = process.argv.slice(2);
const parser = require(parserPath);
const maxLocals = 200;

function checkLocals(node, count) {
    if (count > maxLocals) {
        throw new Error('Line ' + node.loc.start.line + ': more than ' + maxLocals + ' active local variables.');
    }
}

function checkBlock(body, activeLocals) {
    for (const statement of body) {
        switch (statement.type) {
            case 'LocalStatement':
                activeLocals += statement.variables.length;
                break;
            case 'FunctionDeclaration':
                if (statement.isLocal) activeLocals++;
                break;
            case 'ForNumericStatement':
            case 'ForGenericStatement': {
                // Lua reserves three control variables in addition to the loop variables.
                const loopLocals = activeLocals + 3 + (statement.variables?.length ?? 1);
                checkLocals(statement, loopLocals);
                checkBlock(statement.body, loopLocals);
                break;
            }
            case 'IfStatement':
                for (const clause of statement.clauses) checkBlock(clause.body, activeLocals);
                break;
            case 'DoStatement':
            case 'WhileStatement':
            case 'RepeatStatement':
                checkBlock(statement.body, activeLocals);
                break;
        }
        checkLocals(statement, activeLocals);
    }
}

function checkNode(node) {
    if (node.type === 'Chunk') {
        checkBlock(node.body, 0);
    } else if (node.type === 'FunctionDeclaration') {
        const method = node.identifier?.indexer === ':';
        const parameters = node.parameters.filter(parameter => parameter.type === 'Identifier');
        const activeLocals = parameters.length + Number(method);
        checkLocals(node, activeLocals);
        checkBlock(node.body, activeLocals);
    }
}

for (const file of files) {
    try {
        parser.parse(fs.readFileSync(file, 'utf8'), { luaVersion: '5.1', locations: true, onCreateNode: checkNode });
        console.log('Lua 5.1 OK: ' + file);
    } catch (error) {
        console.error(file + ': ' + error.message);
        process.exitCode = 1;
    }
}
'@ | & $node.Source - $parser @luaPaths
if ($LASTEXITCODE -ne 0) {
    throw 'Lua 5.1 check failed.'
}

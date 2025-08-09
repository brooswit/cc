local function fetchData(url)
    print("Fetching " .. url .. "...")
    local req = http.get(url)
    if req == nil then
        print("Cannot fetch " .. url .. "!")
        return
    end
    return req.readAll()
end

local function saveData(data, filename)
    print("Saving " .. filename .. "...")
    local f = fs.open(filename, "w")
    if f == nil then
        print("Cannot save " .. filename .. "!")
        return
    end
    f.write(data)
    f.close()
end

local function determineFileName(path)
    local fileName = path:match("[^/]+$")
    if fileName == nil then
        return
    end
    return fileName
end

local function download(url, path, overwrite)
    print("Downloading " .. url .. "...")
    local fileName = determineFileName(url)
    if path == nil then
        path = "./"
    end
    path = path .. fileName
    if fs.exists(path) and not overwrite then
        print("File already exists: " .. path)
        return false
    end
    local fileData = fetchData(url)
    if fileData then
        saveData(fileData, path)
        print("Downloaded " .. url .. "!")
        return true
    else
        print("Failed to download " .. url .. "!")
        return false
    end
end

-- Resolve relative or absolute paths against the manifest URL.
local function resolveUrl(baseUrl, path)
    if path == nil then
        return nil
    end
    if type(path) ~= "string" then
        return nil
    end
    if path:match("^https?://") then
        return path
    end

    local origin = baseUrl:match("^(https?://[^/]+)")
    local baseDir = baseUrl:match("^(.*)/")

    if path:sub(1, 1) == "/" then
        if origin then
            return origin .. path
        else
            return path
        end
    else
        if baseDir then
            return baseDir .. "/" .. path
        else
            return path
        end
    end
end

-- Keep track of manifests that have already been installed to avoid cycles.
local installedUrls = {}

local function install(url)
    if installedUrls[url] then
        print("Already installed " .. url .. ", skipping.")
        return
    end
    installedUrls[url] = true

    print("Installing from manifest " .. url .. "...")
    local manifestData = fetchData(url)
    if manifestData == nil then
        print("Cannot fetch manifest " .. url .. "!")
        return
    end

    local manifest, err = textutils.unserializeJSON(manifestData)
    if not manifest then
        print("Failed to parse manifest: " .. tostring(err))
        return
    end

    if type(manifest.download) == "table" then
        for _, entry in ipairs(manifest.download) do
            local resolved = resolveUrl(url, entry)
            if resolved then
                download(resolved)
            end
        end
    end

    if type(manifest.install) == "table" then
        for _, entry in ipairs(manifest.install) do
            local resolved = resolveUrl(url, entry)
            if resolved then
                install(resolved)
            end
        end
    end

    print("Installed " .. url .. "!")
end

local function printHelp()
    print("Usage: cc <command> [url]")
    print("")
    print("Commands:")
    print("  install <url>   Install from a manifest JSON at <url>")
    print("  download <url>  Download a single file from <url>")
    print("  help            Show this help message")
end

-- CLI entrypoint: only runs when invoked directly with arguments
local __args = {...}
local command = __args[1]
local url = __args[2]

if command == nil or command == "help" then
    printHelp()
elseif command == "install" then
    if not url then
        print("Missing URL for 'install'")
        print("")
        printHelp()
    else
        install(url)
    end
elseif command == "download" then
    if not url then
        print("Missing URL for 'download'")
        print("")
        printHelp()
    else
        download(url)
    end
else
    print("Unknown command: " .. tostring(command))
    print("")
    printHelp()
end

return {
    download = download,
    install = install
}

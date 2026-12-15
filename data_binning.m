function bins = data_binning(nBins, spikeMat)
    [nTrials, nSamples] = size(spikeMat);
    assert(mod(nSamples, nBins) == 0, ...
        'The number of samples must be divisible by nBins.');

    samplesPerBin = nSamples / nBins;
    grouped = reshape(double(spikeMat), nTrials, samplesPerBin, nBins);
    bins = reshape(sum(grouped, 2), nTrials, nBins);
end
/*
 * CAMKII concentration ratio measuring in dendritic spines
 *
 * Authors:
 *   - Sacha Briand Homsy, with the help of Anna Meshcheriakov
 *
 * Contact : sacha.briand--homsy@ens.psl.eu
 * Description:
 *   Batch ImageJ/Fiji macro for dendritic spine analysis.
 *   The script processes paired channel images, extracts dendritic masks,
 *   identifies colocalized puncta, and measures CAMKII intensity in
 *   dendrite-associated regions.
 *
 * Inputs:
 *   - Folder containing .tif images
 *
 * Outputs:
 *   - Processed TIFF images
 *   - ROI ZIP archives
 *   - CSV result tables
 *
 * Notes:
 *   - Designed for batch processing.
 *   - Channel naming and folder structure must match the original workflow.
 */

// --- Batch setup ---

sourcedir = getDirectory("Select source folder to process");
destdir = getDirectory("Select results folder to process");
list = getFileList(sourcedir);
setBatchMode(true);
list = getFileList(sourcedir);

// --- Image loop ---

for (v = 0; v < list.length; v++) {
	filename = sourcedir + list[v];

	if (!endsWith(filename, "tif")) continue;

	open(filename);

	t = getTitle();
	t = substring(t, 0, lengthOf(t) - 4);

	imageFolder = destdir + t + "\\\\";
	File.makeDirectory(imageFolder);

	run("Scale Bar...", "width=10 height=100 horizontal bold overlay");
	run("Duplicate...", "title=img duplicate");
	run("Split Channels");
	run("Set Measurements...", "area mean min integrated median skewness kurtosis display decimal=2");

	// --- CAMKII channel ---

	selectImage("C2-img");
	original = getImageID();
	run("Duplicate...", " ");
	copy = getImageID();
	selectImage(original);
	saveAs("Tiff", imageFolder + t + "_CAMKII");

	selectImage(copy);
	run("Duplicate...", " ");
	copy2 = getImageID();
	setAutoThreshold("Otsu dark 16-bit no-reset");
	run("Analyze Particles...", "size=200-Infinity pixel display clear include add");
	getDimensions(w, h, c, z, p);

	newImage("_dendrite_mask", "8-bit black", w, h, 1);
	setForegroundColor(255, 255, 255);

	n = roiManager("count");
	selectImage("_dendrite_mask");
	for (i = 0; i < n; i++) {
		roiManager("Select", i);
		run("Fill");
	}

	selectImage("_dendrite_mask");
	setThreshold(1, 255);
	run("Convert to Mask");
	run("Options...", "black");
	saveAs("Tiff", imageFolder + t + "_dendrite_mask.tif");

	for (i = 0; i < 3; i++) {
		run("Dilate");
	}

	roiManager("deselect");
	roiManager("combine");
	roiManager("add");
	rcount = roiManager("count");
	for (j = 0; j < rcount - 1; j++) {
		roiManager("select", 0);
		roiManager("delete");
	}
	roiManager("Save", imageFolder + t + "_entire_dendrite.zip");

	selectImage(copy);
	roiManager("select", 0);
	run("Clear Outside");
	saveAs("Tiff", imageFolder + t + "_CAMKII_dendrite.tif");
	roiManager("reset");

	run("Difference of Gaussians", "sigma1=4 sigma2=1 enhance");
	setAutoThreshold("Default dark 16-bit no-reset");
	setOption("BlackBackground", true);
	run("Convert to Mask");
	run("Dilate");
	run("Watershed");
	saveAs("Tiff", imageFolder + t + "_CAMKII_mask");
	run("Analyze Particles...", "size=4-80 pixel display clear include add");
	run("Clear Results");

	newImage("_CAMKII_mask_filtered", "8-bit black", 1024, 1024, 1);
	roiManager("Fill");
	saveAs("Tiff", imageFolder + t + "_CAMKII_mask_filtered.tif");

	open(imageFolder + t + "_CAMKII_dendrite.tif");
	roiManager("UseNames", "true");
	roiManager("Measure");
	for (row = 0; row < nResults; row++) {
		subtracted = getResult("Mean", row) - getResult("Min", row);
		setResult("Mean-min", row, subtracted);
	}
	updateResults();
	saveAs("Results", imageFolder + t + "_CAMKII.csv");
	roiManager("UseNames", "false");
	roiManager("Save", imageFolder + t + "_dilated_CAMKII_mask.zip");
	roiManager("reset");
	run("Close");

	// --- Gephyrin channel ---

	selectImage("C1-img");
	original = getImageID();
	run("Duplicate...", " ");
	copy = getImageID();
	selectImage(original);
	saveAs("Tiff", imageFolder + t + "_gephyrin");

	selectImage(copy);
	run("Duplicate...", " ");
	roiManager("Open", imageFolder + t + "_entire_dendrite.zip");
	roiManager("select", 0);
	run("Clear Outside");
	saveAs("Tiff", imageFolder + t + "_gephyrin_dendrite.tif");
	roiManager("reset");

	run("Difference of Gaussians", "sigma1=4 sigma2=1 enhance");
	setAutoThreshold("Default dark 16-bit no-reset");
	setOption("BlackBackground", true);
	run("Convert to Mask");
	run("Dilate");
	saveAs("Tiff", imageFolder + t + "_gephyrin_mask");
	run("Analyze Particles...", "size=4-70 pixel display clear include add");
	run("Clear Results");

	newImage("_gephyrin_mask_filtered", "8-bit black", 1024, 1024, 1);
	setForegroundColor(255, 255, 255);
	roiManager("Fill");
	saveAs("Tiff", imageFolder + t + "_gephyrin_mask_filtered.tif");

	selectImage(copy);
	roiManager("UseNames", "true");
	roiManager("Measure");
	for (row = 0; row < nResults; row++) {
		subtracted = getResult("Mean", row) - getResult("Min", row);
		setResult("Mean-min", row, subtracted);
	}
	updateResults();
	saveAs("Results", imageFolder + t + "_gephyrin.csv");
	roiManager("UseNames", "false");
	roiManager("Save", imageFolder + t + "_dilated_gephyrin_mask.zip");
	run("Close");

	// --- Colocalization ---

	imageCalculator("AND create", t + "_gephyrin_mask_filtered.tif", t + "_CAMKII_mask_filtered.tif");
	saveAs("Tiff", imageFolder + t + "_gephyrin_CAMKII_coloc.tif");
	setAutoThreshold("Default dark 16-bit no-reset");
	run("Convert to Mask");
	run("Analyze Particles...", "size=0-infinity pixel display exclude clear add");

	roiCount = roiManager("count");
	if (roiCount == 0) {
		print("No overlap between gephyrin and CAMKII ROIs found in " + t + ", skipping image...");
		roiManager("reset");
		continue;
	}
	run("Clear Results");
	roiManager("Save", imageFolder + t + "_gephyrin_CAMKII_coloc.zip");
	roiManager("reset");

	// --- CAMKII ROIs overlapping gephyrin ---

	selectImage(t + "_gephyrin_CAMKII_coloc.tif");
	roiManager("Open", imageFolder + t + "_dilated_CAMKII_mask.zip");
	roiCount = roiManager("count");
	print(roiCount);

	for (j = roiCount - 1; j >= 0; j--) {
		roiManager("Select", j);
		run("Measure");
		median_intensity = getResult("Median");
		if (median_intensity == 0) {
			roiManager("Select", j);
			roiManager("Delete");
		}
	}

	roiCount = roiManager("count");
	if (roiCount == 0) {
		print("No overlap between CAMKII and gephyrin ROIs found in " + t + ", skipping image...");
		roiManager("reset");
		continue;
	}
	print(roiCount);
	run("Clear Results");
	open(imageFolder + t + "_CAMKII.tif");
	roiManager("Deselect");
	roiManager("UseNames", "true");
	roiManager("Measure");
	saveAs("Results", imageFolder + t + "_colocalized_CAMKII.csv");
	roiManager("UseNames", "false");
	roiManager("Save", imageFolder + t + "_colocalized_CAMKII.zip");
	roiManager("reset");

	// --- Gephyrin ROIs overlapping CAMKII ---

	selectImage(t + "_gephyrin_CAMKII_coloc.tif");
	roiManager("Open", imageFolder + t + "_dilated_gephyrin_mask.zip");
	roiCount = roiManager("count");
	print(roiCount);

	for (j = roiCount - 1; j >= 0; j--) {
		roiManager("Select", j);
		run("Measure");
		median_intensity = getResult("Median");
		if (median_intensity == 0) {
			roiManager("Select", j);
			roiManager("Delete");
		}
	}

	roiCount = roiManager("count");
	if (roiCount == 0) {
		print("No overlap between gephyrin and CAMKII ROIs found in " + t + ", skipping image...");
		roiManager("reset");
		continue;
	}
	print(roiCount);
	run("Clear Results");
	open(imageFolder + t + "_gephyrin_dendrite.tif");
	roiManager("Deselect");
	roiManager("UseNames", "true");
	roiManager("Measure");
	saveAs("Results", imageFolder + t + "_colocalized_gephyrin.csv");
	roiManager("UseNames", "false");
	roiManager("Save", imageFolder + t + "_colocalized_gephyrin.zip");
	roiManager("reset");

	// --- Non-colocalized gephyrin ---

	selectImage(t + "_gephyrin_CAMKII_coloc.tif");
	roiManager("Open", imageFolder + t + "_dilated_gephyrin_mask.zip");
	roiCount = roiManager("count");
	print(roiCount);

	for (j = roiCount - 1; j >= 0; j--) {
		roiManager("Select", j);
		run("Measure");
		mean_intensity = getResult("Mean");
		if (mean_intensity > 0) {
			roiManager("Select", j);
			roiManager("Delete");
		}
	}

	roiCount = roiManager("count");
	if (roiCount == 0) {
		print("No non-colocalized gephyrin clusters found in " + t + ", skipping image...");
		roiManager("reset");
		continue;
	}
	print(roiCount);
	run("Clear Results");
	selectImage(t + "_gephyrin_dendrite.tif");
	roiManager("Deselect");
	roiManager("UseNames", "true");
	roiManager("Measure");
	saveAs("Results", imageFolder + t + "_non_colocalized_gephyrin.csv");
	roiManager("UseNames", "false");
	roiManager("Save", imageFolder + t + "_non_colocalized_gephyrin.zip");
	roiManager("reset");

	// --- Dendritic non-colocalized gephyrin spots ---

	open(imageFolder + t + "_dendrite_mask.tif");
	run("Duplicate...", " ");
	run("Dilate");
	roiManager("Open", imageFolder + t + "_non_colocalized_gephyrin.zip");
	roiCount = roiManager("count");
	print(roiCount);

	for (j = roiCount - 1; j >= 0; j--) {
		roiManager("Select", j);
		run("Measure");
		mean_intensity = getResult("Mean");
		if (mean_intensity == 0) {
			roiManager("Select", j);
			roiManager("Delete");
		}
	}

	roiCount = roiManager("count");
	if (roiCount == 0) {
		print("No overlap between non-colocalized gephyrin and dendrite found in " + t + ", skipping image...");
		roiManager("reset");
		continue;
	}

	for (i = 0; i < roiCount; i++) {
		roiManager("select", i);
		roiManager("Rename", "dendritic_non_colocalized_gephyrin_ROI_" + i);
	}
	print(roiCount);
	roiManager("Save", imageFolder + t + "dendritic_non_colocalized_gephyrin.zip");
	roiManager("reset");
	run("Clear Results");

	// --- Dendritic colocalized CAMKII spots ---

	open(imageFolder + t + "_dendrite_mask.tif");
	roiManager("Deselect");
	run("Duplicate...", " ");
	for (i = 0; i < 3; i++) {
		run("Dilate");
	}

	roiManager("Open", imageFolder + t + "_colocalized_CAMKII.zip");
	roiCount = roiManager("count");
	print(roiCount);

	for (j = roiCount - 1; j >= 0; j--) {
		roiManager("Select", j);
		run("Measure");
		mean_intensity = getResult("Mean");
		if (mean_intensity == 0) {
			roiManager("Select", j);
			roiManager("Delete");
		}
	}

	roiCount = roiManager("count");
	if (roiCount == 0) {
		print("No overlap between colocalized CAMKII and dendrite found in " + t + ", skipping image...");
		roiManager("reset");
		continue;
	}

	for (i = 0; i < roiCount; i++) {
		roiManager("select", i);
		roiManager("Rename", "ROI_" + i);
	}
	print(roiCount);
	roiManager("Save", imageFolder + t + "dendritic_colocalized_CAMKII.zip");
	run("Clear Results");

	// --- Remove synaptic area from dendrite mask ---

	open(imageFolder + t + "_dendrite_mask.tif");
	run("Duplicate...", " ");
	nRoi = roiManager("count");
	if (nRoi == 0) {
		exit("Aucune ROI dans le ROI Manager.");
	}

	for (i = 0; i < nRoi; i++) {
		roiManager("select", i);
		run("Enlarge...", "enlarge=1 pixel=1 edge=Inside");
		roiManager("Update");
	}

	setForegroundColor(0, 0, 0);

	for (i = 0; i < nRoi; i++) {
		roiManager("Select", i);
		run("Clear");
	}

	roiManager("reset");
	run("Options...", "black");
	setThreshold(1, 255);
	run("Convert to Mask");

	print(nRoi + " ROIs supprimées de l'image binaire.");
	run("Analyze Particles...", "size=25-Infinity pixel display clear add composite");

	// --- Build final dendrite mask ---

	open(imageFolder + t + "_dendrite_mask.tif");
	getDimensions(w, h, c, z, p);

	newImage("_final_dendrite_mask", "8-bit black", w, h, 1);
	setForegroundColor(255, 255, 255);

	n = roiManager("count");
	selectImage("_final_dendrite_mask");
	for (i = 0; i < n; i++) {
		roiManager("Select", i);
		run("Fill");
	}

	selectImage("_final_dendrite_mask");
	setThreshold(1, 255);
	run("Convert to Mask");
	run("Options...", "black");
	saveAs("Tiff", imageFolder + t + "_final_dendrite_mask.tif");
	roiManager("reset");

	// --- Draw the line ---

	selectImage(t + "_final_dendrite_mask.tif");
	roiManager("open", imageFolder + t + "dendritic_colocalized_CAMKII.zip");

	shaftLength = 3;
	rSearch = 10;

	getDimensions(width, height, channels, slices, frames);
	run("Clear Results");

	nRoi = roiManager("count");
	successCount = 0;

	for (i = 0; i < nRoi; i++) {
		roiManager("deselect");
		roiManager("Select", i);

		getSelectionBounds(xRoi, yRoi, wRoi, hRoi);
		centerX = xRoi - 0.5 + wRoi / 2.0;
		centerY = yRoi - 0.5 + hRoi / 2.0;
		makePoint(centerX, centerY);
		roiManager("add");

		candX = newArray();
		candY = newArray();
		candDist = newArray();

		for (dy = -rSearch; dy <= rSearch; dy++) {
			yy = round(centerY + dy);
			if (yy < 0 || yy >= height) continue;

			for (dx = -rSearch; dx <= rSearch; dx++) {
				xx = round(centerX + dx);
				if (xx < 0 || xx >= width) continue;

				if (getPixel(xx, yy) > 127) {
					dist = sqrt((xx - centerX) * (xx - centerX) + (yy - centerY) * (yy - centerY));
					if (candX.length < 1000) {
						candX = Array.concat(candX, xx);
						candY = Array.concat(candY, yy);
						candDist = Array.concat(candDist, dist);
					}
				}
			}
		}

		indices = Array.getSequence(candDist.length);
		Array.sort(candDist, indices);

		sortedX = newArray();
		sortedY = newArray();
		for (j = 0; j < 1000 && j < indices.length; j++) {
			sortedX = Array.concat(sortedX, candX[indices[j]]);
			sortedY = Array.concat(sortedY, candY[indices[j]]);
		}

		shaftFound = false;

		for (c = 0; c < sortedX.length && !shaftFound; c++) {
			dendriteX = sortedX[c];
			dendriteY = sortedY[c];

			dxDir = dendriteX - centerX;
			dyDir = dendriteY - centerY;
			dirLength = sqrt(dxDir * dxDir + dyDir * dyDir);

			dxUnit = dxDir / dirLength;
			dyUnit = dyDir / dirLength;

			endX = dendriteX;
			endY = dendriteY;

			perpX = -dyUnit;
			perpY = dxUnit;

			shaftOK90 = true;
			for (s = -1.5; s <= 1.5; s += 0.5) {
				testX = endX + s * perpX;
				testY = endY + s * perpY;
				xxTest = round(testX);
				yyTest = round(testY);

				if (xxTest < 0 || xxTest >= width || yyTest < 0 || yyTest >= height ||
					getPixel(xxTest, yyTest) <= 127) {
					shaftOK90 = false;
					break;
				}
			}

			if (shaftOK90) {
				shaftFound = true;

				run("Select None");
				makeLine(endX - 1.5 * perpX, endY - 1.5 * perpY,
						 endX + 1.5 * perpX, endY + 1.5 * perpY, 1);
				roiManager("Add");
				newIndex = roiManager("count") - 1;
				roiManager("select", newIndex);
				roiManager("Rename", "shaft_" + i);

				successCount++;
				print("ROI " + i + " : shaft OK (90°, candidate=" + c + ")");
				continue;
			}

			extendedX = endX + 1.5 * dxUnit;
			extendedY = endY + 1.5 * dyUnit;
			xxExt = round(extendedX);
			yyExt = round(extendedY);
			if (xxExt < 0 || xxExt >= width || yyExt < 0 || yyExt >= height ||
				getPixel(xxExt, yyExt) <= 127) continue;

			angleStep = 18;
			shaftOKFlex = false;
			for (ao = 0; ao < 10 && !shaftOKFlex; ao++) {
				angleOffset = ao * angleStep - 90;
				angleRad = (angleOffset + 90) * 2 * PI / 360;
				perpX = cos(angleRad);
				perpY = sin(angleRad);

				shaftOK = true;
				for (s = -1.5; s <= 1.5; s += 0.5) {
					testX = xxExt + s * perpX;
					testY = yyExt + s * perpY;
					xxTest = round(testX);
					yyTest = round(testY);

					if (xxTest < 0 || xxTest >= width || yyTest < 0 || yyTest >= height ||
						getPixel(xxTest, yyTest) <= 127) {
						shaftOK = false;
						break;
					}
				}

				if (shaftOK) {
					shaftOKFlex = true;
					shaftFound = true;

					run("Select None");
					makeLine(xxExt - 1.5 * perpX, yyExt - 1.5 * perpY,
							 xxExt + 1.5 * perpX, yyExt + 1.5 * perpY, 1);
					roiManager("Add");
					newIndex = roiManager("count") - 1;
					roiManager("select", newIndex);
					roiManager("Rename", "shaft_" + i);
					successCount++;
					print("ROI " + i + " : shaft OK (flex angle=" + (angleOffset + 90) + "°, candidate=" + c + ")");
				}
			}
		}

		roiManager("Save", imageFolder + t + "normalized_dendritic_colocalized_CAMKII.zip");
		roiManager("Deselect");
		open(imageFolder + t + "_CAMKII_dendrite.tif");
		roiManager("UseNames", "true");
		roiManager("Measure");
		updateResults();
		saveAs("Results", imageFolder + t + "_normalized_dendritic_colocalized_CAMKII.csv");
		roiManager("UseNames", "false");
		run("Clear Results");
		roiManager("Show All");
		print("Shafts OK : " + successCount + "/" + nRoi);
	}
}